// อบแสงนุ่มทั้งโรงเรียนด้วยการยิงรังสี (Embree 4): แสงฟ้า + แดดสะท้อน + หลอดไฟ
// ใช้ผ่าน tools/bake.sh    bake_light bake.bin light.raw inst.raw [จำนวนรังสี]
#include <embree4/rtcore.h>
#include <atomic>
#include <cmath>
#include <cstdio>
#include <cstdint>
#include <cstring>
#include <thread>
#include <unordered_map>
#include <vector>
using std::vector;
struct V { float x, y, z; };
static V operator+(V a, V b) { return {a.x + b.x, a.y + b.y, a.z + b.z}; }
static V operator-(V a, V b) { return {a.x - b.x, a.y - b.y, a.z - b.z}; }
static V operator*(V a, float s) { return {a.x * s, a.y * s, a.z * s}; }
static float dot(V a, V b) { return a.x * b.x + a.y * b.y + a.z * b.z; }
static V cross(V a, V b) { return {a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x}; }
static V norm(V a) { float l = std::sqrt(dot(a, a)); return l > 0 ? a * (1 / l) : V{0, 1, 0}; }
struct Mesh { vector<V> v; vector<uint32_t> m; };
struct Inst { int mesh; V b[3], o; bool lit; V lo, sz; };
struct Rng { uint64_t s; float f() { s ^= s << 13; s ^= s >> 7; s ^= s << 17; return (s >> 40) / 16777216.f; } };

static const V SUN = []{ float p = .74f, y = .80f; return V{std::cos(p) * std::sin(y), std::sin(p), std::cos(p) * std::cos(y)}; }();  // ตรงกับ Sun ใน main.tscn
static const float SUN_E = 2.6f;   // แสงแดดตรง เทียบกับฟ้าโล่ง = 1
static float sky(V d) { return .75f + .5f * (1 - std::fmax(d.y, 0.f)) ; }

static RTCScene scene; static vector<Mesh> M; static vector<float> alb; static vector<uint32_t> flag;
static vector<V> lamps; static vector<float> lampH; static std::unordered_map<int64_t, vector<int>> grid;
static vector<int> geoMesh;   // geomID -> mesh
static int64_t key(int a, int b) { return (int64_t)a * 100003 + b; }

struct Hit { float t; V n; float a; bool back; };
static float tau = 6.2831853f;
// กระจกและน้ำทะลุ, ใบไม้ทะลุบางส่วน
static bool trace(V o, V d, float tmax, Rng &r, Hit *h) {
	float t0 = 1e-3f;
	for (int k = 0; k < 24; k++) {
		RTCRayHit q; q.ray.org_x = o.x; q.ray.org_y = o.y; q.ray.org_z = o.z; q.ray.dir_x = d.x; q.ray.dir_y = d.y; q.ray.dir_z = d.z; q.ray.tnear = t0; q.ray.tfar = tmax; q.ray.time = 0; q.ray.mask = -1; q.ray.flags = 0; q.hit.geomID = RTC_INVALID_GEOMETRY_ID; q.hit.instID[0] = RTC_INVALID_GEOMETRY_ID;
		rtcIntersect1(scene, &q);
		if (q.hit.geomID == RTC_INVALID_GEOMETRY_ID) return false;
		int mesh = geoMesh[q.hit.instID[0]]; uint32_t c = M[mesh].m[q.hit.primID]; int mi = c & 255; uint32_t f = flag[mi];
		if (f == 1 || (f == 2 && r.f() < .42f)) { t0 = q.ray.tfar + 2e-3f; continue; }
		if (h) {
			float mt[12]; rtcGetGeometryTransform(rtcGetGeometry(scene, q.hit.instID[0]), 0, RTC_FORMAT_FLOAT3X4_COLUMN_MAJOR, mt);
			const V *tv = &M[mesh].v[q.hit.primID * 3]; V e1 = tv[2] - tv[0], e2 = tv[1] - tv[0];
			auto X = [&](V a) { return V{mt[0] * a.x + mt[3] * a.y + mt[6] * a.z, mt[1] * a.x + mt[4] * a.y + mt[7] * a.z, mt[2] * a.x + mt[5] * a.y + mt[8] * a.z}; };
			h->n = norm(cross(X(e1), X(e2))); h->t = q.ray.tfar; h->a = std::fmin(alb[mi] * ((c >> 8) / 255.f), .8f); h->back = dot(h->n, d) > 0 && f == 0; if (dot(h->n, d) > 0) h->n = h->n * -1;
		}
		return true;
	}
	return true;
}
struct E2 { float s, l; };   // แสงธรรมชาติ, หลอดไฟ
static float lampAt(V p, V n, Rng &r, int pick) {   // n = 0 -> เฉลี่ยทุกทิศ
	auto it = grid.find(key((int)std::floor(p.x / 9), (int)std::floor(p.z / 9))); if (it == grid.end()) return 0;
	auto &g = it->second; float e = 0; bool sph = dot(n, n) < .1f; int c = (int)g.size(), m = pick && c > pick ? pick : c;
	for (int k = 0; k < m; k++) {
		int id = g[m == c ? k : (int)(r.f() * c) % c]; V L = lamps[id]; L.x += (r.f() - .5f) * .9f; L.z += (r.f() - .5f) * .9f; V d = L - p; float q = dot(d, d), h = lampH[id]; if (q > 9 * h * h || d.y < .02f) continue;
		float l = std::sqrt(q); d = d * (1 / l); float co = sph ? .3f : dot(n, d); if (co <= 0) continue;
		if (!trace(p, d, l - .02f, r, nullptr)) e += co * d.y / (q + .15f) * h * h / 9;
	}
	return e * c / m;
}
static V cosdir(V n, float a, float b) {
	float ph = tau * a, s = std::sqrt(b), z = std::sqrt(1 - b); V t = norm(std::fabs(n.y) < .9f ? cross({0, 1, 0}, n) : cross({1, 0, 0}, n)), u = cross(n, t);
	return norm(t * (s * std::cos(ph)) + u * (s * std::sin(ph)) + n * z);
}
// แสงที่ตกบนจุด p; คืนสัดส่วนรังสีที่ชนด้านหลังผิว (จุดจมอยู่ในผนัง)
static float gather(V p, V n, int N, Rng &r, E2 &out) {
	double s = 0, l = 0; int back = 0; bool sph = dot(n, n) < .1f; float ra = r.f(), rb = r.f();
	for (int i = 0; i < N; i++) {
		float a = std::fmod(ra + i * .754877666f, 1.f), b = std::fmod(rb + i * .569840291f, 1.f); V d;
		if (sph) { float z = 1 - 2 * b, q = std::sqrt(std::fmax(0.f, 1 - z * z)); d = {q * std::cos(tau * a), z, q * std::sin(tau * a)}; } else d = cosdir(n, a, b);
		V o = p; float w = 1;
		for (int k = 0; k < 4; k++) {
			Hit h; if (!trace(o, d, 1e4f, r, &h)) { if (d.y > 0) s += w * sky(d); else s += w * .3f; break; }
			if (h.back) { if (k == 0) back++; break; }
			if (k == 3) break;
			o = o + d * h.t + h.n * 4e-3f; w *= h.a; if (w < .02f) break;
			float c = dot(h.n, SUN); if (c > 0 && !trace(o, SUN, 1e4f, r, nullptr)) s += w * c * SUN_E;
			if (o.y < 20) l += w * lampAt(o, h.n, r, 3);
			d = cosdir(h.n, r.f(), r.f());
		}
	}
	out.s = s / N; out.l = l / N + lampAt(p, n, r, 0); return (float)back / N;
}
template <class F> static void par(int n, int step, F f) {
	std::atomic<int> c{0}; vector<std::thread> T;
	for (unsigned k = 0; k < std::thread::hardware_concurrency(); k++) T.emplace_back([&] { for (int a; (a = c.fetch_add(step)) < n;) for (int i = a; i < a + step && i < n; i++) f(i); });
	for (auto &t : T) t.join();
}
int main(int ac, char **av) {
	FILE *f = fopen(av[1], "rb"); if (!f) return 1; int N = ac > 4 ? atoi(av[4]) : 64;
	auto u32 = [&] { uint32_t v = 0; if (fread(&v, 4, 1, f) != 1) exit(2); return v; }; auto vec = [&] { V v; if (fread(&v, 12, 1, f) != 1) exit(2); return v; };
	vector<Inst> I; vector<float> rec;
	for (uint32_t t; (t = u32());) {
		if (t == 1) { Mesh m; uint32_t n = u32(); m.v.resize(n * 3); m.m.resize(n); if (n && (fread(m.v.data(), 36, n, f) != n || fread(m.m.data(), 4, n, f) != n)) exit(2); M.push_back(std::move(m)); }
		else if (t == 2) { Inst i; i.mesh = u32(); uint32_t n = u32(); i.lit = u32(); i.lo = vec(); i.sz = vec(); while (n--) { i.b[0] = vec(); i.b[1] = vec(); i.b[2] = vec(); i.o = vec(); I.push_back(i); } }
		else if (t == 3) { uint32_t n = u32(); rec.resize(n * 16); if (fread(rec.data(), 64, n, f) != n) exit(2); }
		else if (t == 4) { uint32_t n = u32(); while (n--) { float g; if (fread(&g, 4, 1, f) != 1) exit(2); alb.push_back(g); flag.push_back(u32()); } }
	}
	fclose(f);
	RTCDevice dev = rtcNewDevice(nullptr); scene = rtcNewScene(dev); vector<RTCScene> sub;
	for (auto &m : M) {
		RTCScene s = rtcNewScene(dev); if (!m.m.empty()) { RTCGeometry g = rtcNewGeometry(dev, RTC_GEOMETRY_TYPE_TRIANGLE); m.v.push_back({0, 0, 0}); auto *ix = (uint32_t *)rtcSetNewGeometryBuffer(g, RTC_BUFFER_TYPE_INDEX, 0, RTC_FORMAT_UINT3, 12, m.m.size()); for (size_t k = 0; k < m.m.size() * 3; k++) ix[k] = k; rtcSetSharedGeometryBuffer(g, RTC_BUFFER_TYPE_VERTEX, 0, RTC_FORMAT_FLOAT3, m.v.data(), 0, 12, m.m.size() * 3); rtcCommitGeometry(g); rtcAttachGeometry(s, g); rtcReleaseGeometry(g); }
		rtcCommitScene(s); sub.push_back(s);
	}
	for (auto &i : I) {
		RTCGeometry g = rtcNewGeometry(dev, RTC_GEOMETRY_TYPE_INSTANCE); rtcSetGeometryInstancedScene(g, sub[i.mesh]); float m[12] = {i.b[0].x, i.b[0].y, i.b[0].z, i.b[1].x, i.b[1].y, i.b[1].z, i.b[2].x, i.b[2].y, i.b[2].z, i.o.x, i.o.y, i.o.z};
		rtcSetGeometryTransform(g, 0, RTC_FORMAT_FLOAT3X4_COLUMN_MAJOR, m); rtcCommitGeometry(g); rtcAttachGeometryByID(scene, g, geoMesh.size()); geoMesh.push_back(i.mesh); rtcReleaseGeometry(g);
		if (std::fabs(i.sz.x - 1.22f) < .01f && std::fabs(i.sz.z - .32f) < .01f && i.sz.y < .05f) { V p = i.o; p.y -= .05f; lamps.push_back(p); lampH.push_back(3); }
	}
	rtcCommitScene(scene);
	for (size_t k = 0; k < lamps.size(); k++) { // ห้องเพดานสูงใช้โคมแรงขึ้นตามความสูง
		Hit h; Rng r{k + 7}; V p = lamps[k]; if (trace(p, {0, -1, 0}, 30, r, &h)) lampH[k] = std::fmin(std::fmax(h.t, 3.f), 8.f);
		int a = std::floor(p.x / 9), b = std::floor(p.z / 9), q = (int)std::ceil(lampH[k] * 3 / 9); for (int x = -q; x <= q; x++) for (int z = -q; z <= q; z++) grid[key(a + x, b + z)].push_back(k);
	}
	int nr = rec.size() / 16; const int W = 4096, H = 4096; vector<float> A(W * H * 2, -1.f); size_t tx = 0; for (int k = 0; k < nr; k++) tx += (size_t)(rec[k * 16 + 14] * rec[k * 16 + 15]);
	printf("%zu mesh %zu inst %zu lamp %d tile %.2fM texel\n", M.size(), I.size(), lamps.size(), nr, tx / 1e6);
	vector<std::pair<int, int>> rows; for (int k = 0; k < nr; k++) for (int j = 0; j < (int)rec[k * 16 + 15]; j++) rows.push_back({k, j});
	par(rows.size(), 32, [&](int q) {
		const float *R = &rec[rows[q].first * 16]; int j = rows[q].second, nu = R[14], nv = R[15], px = R[12], py = R[13]; V o{R[0], R[1], R[2]}, u{R[3], R[4], R[5]}, v{R[6], R[7], R[8]}, n{R[9], R[10], R[11]}; float lu = std::sqrt(dot(u, u)), lv = std::sqrt(dot(v, v)); Rng r{(uint64_t)q * 0x9E3779B97F4A7C15ull + 88172645463325252ull}; r.f(); r.f();
		auto at = [](int i, int c, float l) { float t = c > 1 ? i / (c - 1.f) : .5f, e = std::fmin(.05f / std::fmax(l, .01f), .4f); return std::fmin(std::fmax(t, e), 1 - e); };
		for (int i = 0; i < nu; i++) {
			if (dot(n, n) < .1f) { // ทรงกระบอก: เฉลี่ย 6 ทิศรอบผิว
			float c = 0, *w = &A[((size_t)py * W + px) * 2], s = 0, l = 0; for (int k = 0; k < 6; k++) { V d{std::cos(tau * k / 6), 0, std::sin(tau * k / 6)}; E2 e; if (gather(o + d * (lu + .03f), d, N, r, e) < .35f) s += e.s, l += e.l, c++; }
			if (c) w[0] = s / c, w[1] = l / c; continue; }

			V p = o + u * at(i, nu, lu) + v * at(j, nv, lv) + n * .006f; E2 e; float b = gather(p, n, nu * nv > 500000 ? N * 3 / 4 : i == 0 || j == 0 || i == nu - 1 || j == nv - 1 ? N * 2 : N, r, e); float *w = &A[((size_t)(py + j) * W + px + i) * 2]; if (b < .35f) { w[0] = e.s / std::fmax(1 - b, .3f); w[1] = e.l / std::fmax(1 - b, .3f); } }
	});
	// เติมจุดที่จมในผนัง แล้วเกลี่ยสัญญาณรบกวนภายในช่องเดียวกัน
	par(nr, 64, [&](int k) {
		const float *R = &rec[k * 16]; int nu = R[14], nv = R[15], px = R[12], py = R[13]; if (nu * nv < 2) { float *w = &A[((size_t)py * W + px) * 2]; if (w[0] < 0) w[0] = .25f, w[1] = .0f; return; }
		auto P = [&](int i, int j) { return &A[((size_t)(py + j) * W + px + i) * 2]; }; vector<float> B(nu * nv * 2);
		for (int pass = 0; pass < 8; pass++) { bool any = false; for (int j = 0; j < nv; j++) for (int i = 0; i < nu; i++) { float *w = P(i, j); float a = 0, b = 0, c = 0; if (w[0] < 0) { for (int y = -1; y < 2; y++) for (int x = -1; x < 2; x++) { int X = i + x, Y = j + y; if (X < 0 || Y < 0 || X >= nu || Y >= nv) continue; float *z = P(X, Y); if (z[0] >= 0) a += z[0], b += z[1], c++; } any = true; } float *q = &B[(j * nu + i) * 2]; if (c > 0) q[0] = a / c, q[1] = b / c; else q[0] = w[0], q[1] = w[1]; } for (int j = 0; j < nv; j++) for (int i = 0; i < nu; i++) memcpy(P(i, j), &B[(j * nu + i) * 2], 8); if (!any) break; }
		for (int j = 0; j < nv; j++) for (int i = 0; i < nu; i++) if (P(i, j)[0] < 0) P(i, j)[0] = .05f, P(i, j)[1] = 0;
		for (int pass = 0; pass < 2; pass++) { for (int j = 0; j < nv; j++) for (int i = 0; i < nu; i++) { float a = 0, b = 0, c = 0; int kx = i > 0 && i < nu - 1, ky = j > 0 && j < nv - 1; /* ขอบไม่เกลี่ยเข้าด้านใน รอยต่อระหว่างแผ่นจึงตรงกัน */ for (int y = -ky; y <= ky; y++) for (int x = -kx; x <= kx; x++) { float *z = P(i + x, j + y); float g = (x ? 1 : 2) * (y ? 1 : 2); a += z[0] * g; b += z[1] * g; c += g; } float *q = &B[(j * nu + i) * 2]; q[0] = a / c; q[1] = b / c; } for (int j = 0; j < nv; j++) for (int i = 0; i < nu; i++) memcpy(P(i, j), &B[(j * nu + i) * 2], 8); }
	});
	FILE *g = fopen(av[2], "wb"); fwrite(A.data(), 4, A.size(), g); fclose(g);
	vector<int> L; for (size_t k = 0; k < I.size(); k++) if (I[k].lit) L.push_back(k); vector<float> Z(L.size() * 2);
	par(L.size(), 16, [&](int q) {
		const Inst &i = I[L[q]]; Rng r{(uint64_t)q * 0x9E3779B97F4A7C15ull + 362436069ull}; r.f(); r.f(); V c = i.o + i.b[0] * (i.lo.x + i.sz.x / 2) + i.b[1] * (i.lo.y + i.sz.y / 2) + i.b[2] * (i.lo.z + i.sz.z / 2); E2 sum{0, 0}; float cnt = 0; V half[3] = {i.b[0] * (i.sz.x / 2), i.b[1] * (i.sz.y / 2), i.b[2] * (i.sz.z / 2)};
		for (int ax = 0; ax < 3; ax++) for (int k = -1; k < 2; k += 2) { // เฉลี่ยรอบชิ้น ด้านที่จมผนังหรือพื้นไม่นับ
			float l = std::sqrt(dot(half[ax], half[ax])); V p = c + half[ax] * (k * (l + .08f) / std::fmax(l, .001f)); E2 e; float b = gather(p, {0, 0, 0}, N * 2, r, e);
			if (b < .3f && e.s + e.l > .01f) { float w = ax == 1 && k == 1 ? 2 : 1; sum.s += e.s * w; sum.l += e.l * w; cnt += w; }
		}
		Z[q * 2] = cnt ? sum.s / cnt : -1; Z[q * 2 + 1] = cnt ? sum.l / cnt : 0;
	});
	g = fopen(av[3], "wb"); fwrite(Z.data(), 4, Z.size(), g); fclose(g); return 0;
}
