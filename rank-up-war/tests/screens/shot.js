const {chromium}=require('playwright'),fs=require('fs');
// node shot.js <folder> [pattern] [full]: the screens run.luau wrote, as pictures; `full` shows what lies further down a list too
const DIR=process.argv[2]||'/tmp',ONLY=new RegExp(process.argv[3]||''),FULL=process.argv[4]=='full';
const D=JSON.parse(fs.readFileSync(DIR+'/screens.json'));
const fix=n=>{if(!Array.isArray(n.c))n.c=[];n.c.forEach(fix)};Object.values(D.shots).forEach(fix);
const page_=(tree)=>`<html><head><style>body{margin:0;background:linear-gradient(#8fb0cf,#cfd3c8 45%,#a08a63 46%,#6f6844);width:${D.W}px;height:${D.H+(FULL?900:0)}px;overflow:hidden;position:relative}div{position:absolute;box-sizing:border-box;white-space:pre}</style></head><body><script>
const T=${JSON.stringify(tree)},W=${D.W},H=${D.H};
const col=(c,a)=>'rgba('+c.map(Math.round).join(',')+','+a+')';
function draw(n,par,pw,ph,over){const p=n.p,cn=p.ClassName;
 if(!['Frame','TextLabel','TextButton','ImageLabel','ScrollingFrame','ViewportFrame'].includes(cn))return null;
 if(p.Visible===false)return null;
 let s=p.Size,w=s[0]*pw+s[1],h=s[2]*ph+s[3];if(p.SizeConstraint&&p.SizeConstraint.includes('YY'))w=s[0]*ph+s[1];
 const e=document.createElement('div');const kid=c=>n.c.filter(x=>x.p.ClassName==c);
 const pad=kid('UIPadding')[0];const scale=(kid('UIScale')[0]||{p:{Scale:1}}).p.Scale||1;
 const fam=(p.FontFace||'').includes('Oswald')?'Oswald':'RC';
 e.style.fontFamily=fam=='Oswald'?'Oswald,"Arial Narrow"':'"Roboto Condensed","Arial Narrow","Liberation Sans Narrow"';e.style.fontWeight=fam=='Oswald'?700:400;
 e.style.fontSize=((p.TextSize||14)*(fam=='Oswald'?0.68:0.86))+'px';
 par.appendChild(e);
 if(p.Text!==undefined&&(cn=='TextLabel'||cn=='TextButton')){const t=document.createElement('span');if(p.RichText)t.innerHTML=p.Text.replace(/<font color="(#\\w+)">/g,'<span style="color:$1">').replace(/<\\/font>/g,'</span>');else t.textContent=p.Text;e.appendChild(t);e.style.display='flex';
  const x=p.TextXAlignment||'Center',y=p.TextYAlignment||'Center';e.style.justifyContent=x.includes('Left')?'flex-start':x.includes('Right')?'flex-end':'center';e.style.alignItems=y.includes('Top')?'flex-start':'center';
  e.style.color=col(p.TextColor3||[0,0,0],1-(p.TextTransparency||0));if(p.TextWrapped){t.style.whiteSpace='pre-wrap'}
  if(p.TextStrokeTransparency<1)e.style.textShadow='0 0 2px rgba(0,0,0,.8)';}
 if(p.AutomaticSize&&p.AutomaticSize.includes('X')){e.style.width='auto';w=e.getBoundingClientRect().width+(pad?pad.p.PaddingLeft[1]+pad.p.PaddingRight[1]:0)}
 let x=p.Position[0]*pw+p.Position[1]-p.AnchorPoint[0]*w,y=p.Position[2]*ph+p.Position[3]-p.AnchorPoint[1]*h;
 if(over){x=over[0]??x;y=over[1]??y;if(over[2])w=over[2];if(over[3])h=over[3]}
 Object.assign(e.style,{left:x+'px',top:y+'px',width:w+'px',height:h+'px',zIndex:p.ZIndex||1});
 const g=kid('UIGradient')[0],a=1-(p.BackgroundTransparency||0);
 if(a>0){if(g&&g.p.Transparency){e.style.background='linear-gradient('+(90+(g.p.Rotation||0))+'deg,'+g.p.Transparency.map(k=>col(p.BackgroundColor3,a*(1-k[1]))+' '+k[0]*100+'%').join(',')+')'}else e.style.backgroundColor=col(p.BackgroundColor3,a)}
 if(cn=='ImageLabel')e.style.backgroundImage='radial-gradient(circle at 20px 20px,#5d6a3c 9px,transparent 10px),linear-gradient(120deg,#4c5a34,#8a7d55 40%,#4a5733 60%,#7d734c)',e.style.backgroundSize='70px 60px,100% 100%';
 if(cn=='ViewportFrame'){e.style.border='1px dashed #888'}
 const st=kid('UIStroke')[0];if(st&&st.p.Thickness<50)e.style.outline=(st.p.Thickness)+'px solid '+col(st.p.Color,1);
 const cr=kid('UICorner')[0];if(cr)e.style.borderRadius=cr.p.CornerRadius[0]*100+'%';
 if(p.ClipsDescendants||cn=='ScrollingFrame'&&!${FULL})e.style.overflow='hidden';
 const ox=p.AnchorPoint[0]*100+'% '+p.AnchorPoint[1]*100+'%';let tf='';if(p.Rotation)tf+='rotate('+p.Rotation+'deg) ';if(scale!=1){tf+='scale('+scale+')';}
 if(tf){e.style.transform=tf;e.style.transformOrigin=p.Rotation?'50% 50%':ox}
 const list=kid('UIListLayout')[0],grid=kid('UIGridLayout')[0];
 let px=pad?(pad.p.PaddingLeft||[0,0])[1]:0,py=pad&&pad.p.PaddingTop?pad.p.PaddingTop[1]:0;
 const ks=n.c.filter(k=>/^(Frame|Text|Image|Scrolling|Viewport)/.test(k.p.ClassName)&&k.p.Visible!==false);
 if(list||grid)ks.sort((a,b)=>(a.p.LayoutOrder||0)-(b.p.LayoutOrder||0));
 let used=[];let cx=px,cy=py;let col_=0;
 if(pad&&cn!='ScrollingFrame'&&p.Text)e.style.paddingLeft=px+'px';
 for(const k of ks){
  if(grid){const cs=grid.p.CellSize,cp=grid.p.CellPadding;if(cx+cs[1]>w+1){cx=px;cy+=cs[3]+cp[3]}draw(k,e,w,h,[cx,cy,cs[1],cs[3]]);cx+=cs[1]+cp[1];used.push(cy+cs[3])}
  else if(list){const d=draw(k,e,w,h,[0,0]);if(!d)continue;const gp=(list.p.Padding||[0,0])[1];
   if((list.p.FillDirection||'').includes('Horizontal')){d.el.style.left=cx+'px';cx+=d.w+gp;used.push(d)}else{d.el.style.top=cy+'px';if((list.p.HorizontalAlignment||'').includes('Right'))d.el.style.left=(w-d.w)+'px';else d.el.style.left=px+'px';cy+=d.h+gp;used.push(d)}}
  else draw(k,e,w,h)}
 if(list&&(list.p.VerticalAlignment||'').includes('Bottom')){const off=h-cy+(list.p.Padding||[0,0])[1];used.forEach(d=>d.el.style.top=parseFloat(d.el.style.top)+off+'px')}
 if(list&&(list.p.FillDirection||'').includes('Horizontal')&&(list.p.HorizontalAlignment||'').includes('Center')){const off=(w-cx)/2;used.forEach(d=>d.el.style.left=parseFloat(d.el.style.left)+off+'px')}
 if(p.AutomaticSize&&p.AutomaticSize.includes('Y')&&grid){h=Math.max(0,...used);e.style.height=h+'px'}
 return {el:e,w,h}}
for(const g of T.c.filter(g=>g.p.ClassName=='ScreenGui'&&g.p.Enabled!==false).sort((a,b)=>(a.p.DisplayOrder||0)-(b.p.DisplayOrder||0))){const r=document.createElement('div');Object.assign(r.style,{inset:0,zIndex:g.p.DisplayOrder,isolation:'isolate'});document.body.appendChild(r);for(const c of g.c)draw(c,r,W,H)}
</script></body></html>`;
(async()=>{const b=await chromium.launch();const pg=await b.newPage({viewport:{width:D.W,height:D.H+(FULL?900:0)}});pg.on('pageerror',e=>console.log('ERR',e.message));
for(const k in D.shots){if(!ONLY.test(k))continue;fs.writeFileSync(DIR+'/p.html',page_(D.shots[k]));await pg.goto('file://'+DIR+'/p.html');await pg.screenshot({path:`${DIR}/${k}${FULL?'-full':''}.png`})}await b.close()})();
