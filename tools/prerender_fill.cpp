// เติมเฟรมระหว่างเฟรมหลักของ tools/prerender.py: ฉากอยู่นิ่ง จึงหาตำแหน่งจริงของทุกพิกเซลด้วยการยิงรังสี (Embree)
// แล้วดึงสีจากเฟรมหลักที่มองเห็นจุดเดียวกัน   prerender_fill geom.bin keydir outdir ช็อต [W H [เฟรมแรก เฟรมท้าย [เกณฑ์รายงาน %]]]   อ่าน/เขียน .ppm
#include <embree4/rtcore.h>
#include <atomic>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <string>
#include <thread>
#include <vector>
using std::vector;
struct V { float x, y, z; };
static V operator+(V a, V b) { return {a.x + b.x, a.y + b.y, a.z + b.z}; }
static V operator-(V a, V b) { return {a.x - b.x, a.y - b.y, a.z - b.z}; }
static V operator*(V a, float s) { return {a.x * s, a.y * s, a.z * s}; }
static float dot(V a, V b) { return a.x * b.x + a.y * b.y + a.z * b.z; }
static V cross(V a, V b) { return {a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x}; }
static V norm(V a) { float l = std::sqrt(dot(a, a)); return l > 0 ? a * (1 / l) : a; }
struct Mesh { vector<V> v; vector<float> uv; vector<int> f; };
struct Inst { int m; V b[4]; };
struct Cam { V x, y, z, o; };
struct Tex { int w, h; vector<uint8_t> a; };
static RTCScene sc; static vector<Mesh> M; static vector<Inst> I; static Tex T[2]; static int W = 1280, H = 720; static float foc;
struct Hit { V p, n; bool sky; int gl; };   // gl = จำนวนกระจกที่มองทะลุ
static Hit trace(V o, V d) {
	float t0 = .05f; int gl = 0;
	for (int k = 0; k < 64; k++) {
		RTCRayHit q; q.ray.org_x = o.x; q.ray.org_y = o.y; q.ray.org_z = o.z; q.ray.dir_x = d.x; q.ray.dir_y = d.y; q.ray.dir_z = d.z; q.ray.tnear = t0; q.ray.tfar = 2500; q.ray.time = 0; q.ray.mask = -1; q.ray.flags = 0; q.hit.geomID = RTC_INVALID_GEOMETRY_ID; q.hit.instID[0] = RTC_INVALID_GEOMETRY_ID;
		rtcIntersect1(sc, &q); if (q.hit.geomID == RTC_INVALID_GEOMETRY_ID) break;
		const Inst &i = I[q.hit.instID[0]]; const Mesh &m = M[i.m]; int pr = q.hit.primID, f = m.f[pr]; bool pass = f == 1;
		if (f > 1) { const float *u = &m.uv[pr * 6]; float a = q.hit.u, b = q.hit.v, c = 1 - a - b, s = u[0] * c + u[2] * a + u[4] * b, t = u[1] * c + u[3] * a + u[5] * b; const Tex &x = T[f - 2]; s -= std::floor(s); t -= std::floor(t); pass = x.a[std::min((int)(t * x.h), x.h - 1) * x.w + std::min((int)(s * x.w), x.w - 1)] < 107; }
		if (pass) { gl += f == 1; t0 = q.ray.tfar + 1e-3f; continue; }
		const V *v = &m.v[pr * 3]; V e1 = v[1] - v[0], e2 = v[2] - v[0]; auto R = [&](V a) { return i.b[0] * a.x + i.b[1] * a.y + i.b[2] * a.z; }; V n = norm(cross(R(e1), R(e2))); if (dot(n, d) > 0) n = n * -1;
		return {o + d * q.ray.tfar, n, false, gl};
	}
	return {d, {0, 0, 0}, true, gl};
}
static V dir(const Cam &c, float px, float py) { return norm(c.x * ((px - W * .5f) / foc) + c.y * ((H * .5f - py) / foc) - c.z); }
struct Key { int f; Cam c; vector<float> rgb; vector<Hit> g; vector<float> e; };   // e = ความเชื่อถือของพิกเซล (ขอบวัตถุมีสีปนกัน จึงต่ำ)
template <class F> static void par(int n, F f) { std::atomic<int> c{0}; vector<std::thread> t; for (unsigned k = 0; k < std::thread::hardware_concurrency(); k++) t.emplace_back([&] { for (int a; (a = c++) < n;) f(a); }); for (auto &x : t) x.join(); }
static float cr(float x) { x = std::fabs(x); return x < 1 ? 1.5f * x * x * x - 2.5f * x * x + 1 : x < 2 ? -.5f * x * x * x + 2.5f * x * x - 4 * x + 2 : 0; }
int main(int ac, char **av) {
	FILE *f = fopen(av[1], "rb"); auto rd = [&](void *p, size_t n) { if (fread(p, 1, n, f) != n) exit(2); }; auto i32 = [&] { int v; rd(&v, 4); return v; }; if (!f) return 1; if (ac > 6) W = atoi(av[5]), H = atoi(av[6]);
	for (auto &t : T) { t.w = i32(); t.h = i32(); t.a.resize(t.w * t.h); rd(t.a.data(), t.a.size()); }
	M.resize(i32()); for (auto &m : M) { int n = i32(); m.v.resize(n * 3 + 1); m.uv.resize(n * 6); m.f.resize(n); rd(m.v.data(), n * 36); rd(m.uv.data(), n * 24); rd(m.f.data(), n * 4); }
	I.resize(i32()); for (auto &i : I) { i.m = i32(); rd(i.b, 48); }
	int ns = i32(); float fov; rd(&fov, 4); foc = H * .5f / std::tan(fov / 2); vector<vector<Cam>> S(ns); for (auto &s : S) { s.resize(i32()); rd(s.data(), s.size() * 48); } fclose(f);
	RTCDevice dv = rtcNewDevice(nullptr); sc = rtcNewScene(dv); vector<RTCScene> sub;
	for (auto &m : M) { RTCScene s = rtcNewScene(dv); RTCGeometry g = rtcNewGeometry(dv, RTC_GEOMETRY_TYPE_TRIANGLE); auto *ix = (uint32_t *)rtcSetNewGeometryBuffer(g, RTC_BUFFER_TYPE_INDEX, 0, RTC_FORMAT_UINT3, 12, m.f.size()); for (size_t k = 0; k < m.f.size() * 3; k++) ix[k] = k; rtcSetSharedGeometryBuffer(g, RTC_BUFFER_TYPE_VERTEX, 0, RTC_FORMAT_FLOAT3, m.v.data(), 0, 12, m.f.size() * 3); rtcCommitGeometry(g); rtcAttachGeometry(s, g); rtcReleaseGeometry(g); rtcCommitScene(s); sub.push_back(s); }
	for (size_t k = 0; k < I.size(); k++) { RTCGeometry g = rtcNewGeometry(dv, RTC_GEOMETRY_TYPE_INSTANCE); rtcSetGeometryInstancedScene(g, sub[I[k].m]); rtcSetGeometryTransform(g, 0, RTC_FORMAT_FLOAT3X4_COLUMN_MAJOR, I[k].b); rtcCommitGeometry(g); rtcAttachGeometryByID(sc, g, k); rtcReleaseGeometry(g); }
	rtcCommitScene(sc);
	int si = atoi(av[4]); auto &C = S[si]; vector<Key> K; char nm[512];
	for (int a = 0; a < (int)C.size(); a++) {
		snprintf(nm, 512, "%s/s%02d_%04d.ppm", av[2], si, a); FILE *p = fopen(nm, "rb"); if (!p) continue; int w, h; if (fscanf(p, "P6 %d %d 255", &w, &h) != 2 || w != W || h != H) return 3; fgetc(p); vector<uint8_t> b(W * H * 3); if (fread(b.data(), 1, b.size(), p) != b.size()) return 4; fclose(p);
		Key k; k.f = a; k.c = C[a]; k.rgb.resize(b.size()); for (size_t i = 0; i < b.size(); i++) k.rgb[i] = std::pow(b[i] / 255.f, 2.2f); k.g.resize(W * H); par(H, [&](int y) { for (int x = 0; x < W; x++) k.g[y * W + x] = trace(k.c.o, dir(k.c, x + .5f, y + .5f)); }); k.e.assign(W * H, 1);
		auto df = [&](const Hit &a, const Hit &b) { if (a.sky != b.sky || a.gl != b.gl) return true; if (a.sky) return false; V d = b.p - a.p; return std::fabs(dot(d, a.n)) > .02f + .002f * std::sqrt(dot(a.p - k.c.o, a.p - k.c.o)) && std::fabs(dot(d, b.n)) > .02f; };
		for (int y = 0; y < H; y++) for (int x = 0; x < W; x++) { int i = y * W + x; if (x + 1 < W && df(k.g[i], k.g[i + 1])) k.e[i] = k.e[i + 1] = .06f; if (y + 1 < H && df(k.g[i], k.g[i + W])) k.e[i] = k.e[i + W] = .06f; }
		K.push_back(std::move(k));
	}
	if (K.empty()) return 5; double miss = 0, worst = 0; int at = 0;
	int f0 = ac > 7 ? atoi(av[7]) : 0, f1 = ac > 8 ? atoi(av[8]) : C.size() - 1;
	for (int a = f0; a <= f1; a++) {
		vector<std::pair<float, Key *>> U; float gap = 3; for (size_t k = 1; k < K.size(); k++) if (K[k - 1].f <= a && K[k].f >= a) gap = std::max(gap, (float)(K[k].f - K[k - 1].f)); for (auto &k : K) { float w = 1 - std::fabs(k.f - a) / (gap * 1.5f); if (w > 0) U.push_back({w * w, &k}); }
		vector<uint8_t> out(W * H * 3); vector<uint8_t> hole(W * H); std::atomic<int> bad{0}, weak{0}; const Cam &c = C[a]; static const float sx[4] = {.125f, .625f, .375f, .875f}, sy[4] = {.375f, .125f, .875f, .625f};
		par(H, [&](int y) {
			int lost = 0, soft = 0;
			for (int x = 0; x < W; x++) {
				float s[3] = {0, 0, 0}, sw = 0;
				for (int q = 0; q < 4; q++) {
					Hit h = trace(c.o, dir(c, x + sx[q], y + sy[q])); float r[3] = {0, 0, 0}, rw = 0, dist = h.sky ? 0 : std::sqrt(dot(h.p - c.o, h.p - c.o)), tol = .012f + .0015f * dist;
					for (int pass = 0; pass < 3 && rw < 1e-4f; pass++, soft += rw < 1e-4f) for (auto &u : U) {
						const Key &k = *u.second; V d = h.sky ? h.p : h.p - k.c.o; float z = -dot(d, k.c.z); if (z < .02f) continue; float px = W * .5f + dot(d, k.c.x) / z * foc - .5f, py = H * .5f - dot(d, k.c.y) / z * foc - .5f; if (px < -.5f || py < -.5f || px > W - .5f || py > H - .5f) continue;
						int ix = (int)std::floor(px), iy = (int)std::floor(py); float fx = px - ix, fy = py - iy; float t[3] = {0, 0, 0}, tw = 0, e[3] = {0, 0, 0}, ew = 0; int ok = 0;
						for (int j = -1; j < 3; j++) for (int i = -1; i < 3; i++) {
							int X = std::min(std::max(ix + i, 0), W - 1), Y = std::min(std::max(iy + j, 0), H - 1); const Hit &g = k.g[Y * W + X]; bool m = g.sky == h.sky && (pass || g.gl == h.gl); if (m && !h.sky) { V dd = g.p - h.p; m = pass > 1 ? dot(dd, dd) < .25f + dist * dist * .0004f : std::fabs(dot(dd, h.n)) < tol && dot(g.n, h.n) > .6f && dot(dd, dd) < .04f + dist * dist * .01f; } if (!m) continue;
							ok++; const float *z3 = &k.rgb[(Y * W + X) * 3]; float w = cr(i - fx) * cr(j - fy); for (int n = 0; n < 3; n++) t[n] += z3[n] * w; tw += w; if (i == 0 || i == 1) if (j == 0 || j == 1) { w = (i ? fx : 1 - fx) * (j ? fy : 1 - fy) * k.e[Y * W + X]; for (int n = 0; n < 3; n++) e[n] += z3[n] * w; ew += w; }
						}
						if (ok == 16) { for (int n = 0; n < 3; n++) r[n] += std::max(t[n], 0.f) / tw * u.first; rw += u.first; } else if (ew > .004f) { float w = u.first * ew; for (int n = 0; n < 3; n++) r[n] += e[n] / ew * w; rw += w; }
					}
					if (rw > 1e-4f) { for (int n = 0; n < 3; n++) s[n] += r[n] / rw; sw++; }
				}
				if (sw == 0) { lost++; hole[y * W + x] = 1; continue; }
				for (int n = 0; n < 3; n++) out[(y * W + x) * 3 + n] = (uint8_t)std::min(255.f, std::pow(s[n] / sw, 1 / 2.2f) * 255 + .5f);
			}
			bad += lost; weak += soft;
		});
		for (bool go = bad > 0 && bad < W * H; go;) { // ช่องที่ไม่มีเฟรมไหนเห็นเลย ระบายจากพิกเซลข้าง ๆ เข้าไปทีละชั้น
			go = false; auto old = hole; for (int y = 0; y < H; y++) for (int x = 0; x < W; x++) if (old[y * W + x]) { int c3[3] = {0, 0, 0}, n = 0; for (int j = -1; j < 2; j++) for (int i = -1; i < 2; i++) { int X = x + i, Y = y + j; if (X < 0 || Y < 0 || X >= W || Y >= H || old[Y * W + X]) continue; n++; for (int q = 0; q < 3; q++) c3[q] += out[(Y * W + X) * 3 + q]; } if (n) { for (int q = 0; q < 3; q++) out[(y * W + x) * 3 + q] = c3[q] / n; hole[y * W + x] = 0; go = true; } }
		}
		double q = weak * 25.0 / (W * H); if (q > worst) worst = q, at = a; if (ac > 9 && q > atof(av[9])) printf("%d:%.1f ", a, q); miss = std::max(miss, bad * 100.0 / (W * H)); snprintf(nm, 512, "%s/s%02d_%04d.ppm", av[3], si, a); FILE *p = fopen(nm, "wb"); fprintf(p, "P6\n%d %d\n255\n", W, H); fwrite(out.data(), 1, out.size(), p); fclose(p);
	}
	printf("ช็อต %d  เฟรมหลัก %zu -> %zu เฟรม  พิกเซลที่ไม่มีเฟรมหลักเห็นตรง ๆ มากสุด %.2f%% (เฟรม %d)  ต้องเดา %.2f%%\n", si, K.size(), C.size(), worst, at, miss);
}
