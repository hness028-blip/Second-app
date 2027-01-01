const {chromium}=require('playwright');(async()=>{const b=await chromium.launch();const [,,...a]=process.argv;
for(const x of a){const [f,sel,o,s]=x.split('|');const p=await b.newPage({viewport:{width:1330,height:980},deviceScaleFactor:+(s||1)});await p.goto('file:///tmp/w/'+f);await p.waitForTimeout(400);await p.locator(sel).first().screenshot({path:o,omitBackground:true});await p.close()}
await b.close()})()
