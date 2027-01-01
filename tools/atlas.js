// แปลง tools/atlas.html -> tex/atlas.png + map/atlas.json  (node tools/atlas.js)
const {chromium}=require('playwright'),fs=require('fs'),path=require('path');
(async()=>{const b=await chromium.launch(),p=await b.newPage({viewport:{width:2048,height:2048}});
await p.goto('file://'+path.resolve(__dirname,'atlas.html'));await p.evaluate(()=>document.fonts.ready);await p.waitForTimeout(300);
await p.screenshot({path:path.resolve(__dirname,'../tex/atlas.png')});fs.mkdirSync(path.resolve(__dirname,'../map'),{recursive:true});
fs.writeFileSync(path.resolve(__dirname,'../map/atlas.json'),await p.title());await b.close()})()
