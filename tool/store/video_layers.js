const {chromium}=require('playwright');const fs=require('fs');const path=require('path');
// Background, titles and phone frame of the store video, for video.py. See README.md.
const root=path.resolve(__dirname,'../..').replace(/\\/g,'/'),out=root+'/build/store/video';
const u=p=>'file:///'+(root+'/'+p).replace(/^\//,'');
const scenes=[['home','مهام يومك جاهزة','سجّل جلستك، والتطبيق يرتّب الباقي'],['plan','خطة على قدرك','بعدد الآيات، أو بأرباع الحزب'],['order','ابدأ من حيث تحب','من جزء عمّ، أو أي سورة، أو بترتيبك'],['station','محطة عند كل سورة','أكمل، أو راجع مدة، أو غيّر خطتك'],['stats','اعرف متى تُتمّ','تقدير يتغيّر مع خطتك'],['mistakes','سجّل خطأك لتصلحه','حدّد الكلمة أو الحرف ونوع الخطأ'],['dark','مريح لعينك ليلًا','وضع داكن لكل الشاشات']];
const css=`@font-face{font-family:C;font-weight:700;src:url(${u('assets/fonts/Cairo-Bold.ttf')})}@font-face{font-family:C;font-weight:500;src:url(${u('assets/fonts/Cairo-Medium.ttf')})}
*{box-sizing:border-box;margin:0}body{width:1920px;height:1080px;font-family:C;color:#fff;direction:rtl;overflow:hidden;position:relative}
.t{position:absolute;right:150px;top:0;height:1080px;width:960px;display:flex;flex-direction:column;justify-content:center}
.t b{font-size:104px;line-height:1.5}.t span,.c span{font-weight:500;font-size:48px;line-height:1.6;color:#D5EFE4}
.c{height:1080px;display:flex;flex-direction:column;align-items:center;justify-content:center;text-align:center}.c b{font-size:150px;line-height:1.5}`;
(async()=>{const b=await chromium.launch();const p=await b.newPage({viewport:{width:1920,height:1080}});
const shot=async(name,html)=>{const f=out+'/_page.html';fs.writeFileSync(f,`<meta charset=utf8><style>${css}</style>${html}`);await p.goto('file:///'+f.replace(/^\//,''));await p.evaluate(()=>document.fonts.ready);await p.screenshot({path:`${out}/${name}.png`,omitBackground:true})};
await shot('bg',`<div style="position:absolute;inset:0;background:linear-gradient(#05523F99,#05523F33),url(${u('assets/art/header.webp')}) center/cover"></div>`);
for(const [n,t,s] of scenes)await shot('text-'+n,`<div class=t><b>${t}</b><span>${s}</span></div>`);
await shot('phone',`<div style="position:absolute;left:260px;top:38px;width:500px;height:1004px;border:3px solid #E3B65B;border-radius:56px;box-shadow:inset 0 0 0 10px #0c1512,0 24px 60px #0008"></div>`);
const logo=`<img src="${u('assets/icons/app_icon.png')}" style="width:260px">`;
await shot('intro',`<div class=c>${logo}<b>كُتّاب</b><span>خطة يومية لحفظ القرآن ومراجعته</span></div>`);
await shot('outro',`<div class=c>${logo}<b>كُتّاب</b><span>بلا إعلانات، ولا حساب، ولا إنترنت</span></div>`);
fs.writeFileSync(out+'/scenes.json',JSON.stringify(scenes.map(s=>s[0])));await b.close()})()
