# Madilyn, the cat - 3D text cat made of letters
# Run: right-click this file > "Run with PowerShell"
#  or: powershell -ExecutionPolicy Bypass -File .\madilyn.ps1
# It writes the page to a temp folder and opens it in Edge (or your default browser).

$html = @'
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
<meta name="color-scheme" content="dark">
<title>my baby</title>
<style>
  :root { color-scheme: dark; --bg:#000; --hint:rgba(255,170,210,.6); }
  html, body { margin:0; height:100%; background:var(--bg); overflow:hidden; }
  canvas { display:block; width:100vw; height:100vh; cursor:grab; touch-action:none; }
  canvas.drag { cursor:grabbing; }
  .hint { position:fixed; left:0; right:0; bottom:calc(14px + env(safe-area-inset-bottom,0px)); text-align:center;
          font:12px/1.4 ui-monospace,Menlo,Consolas,monospace; color:var(--hint); pointer-events:none; letter-spacing:.04em;
          transition:opacity 1.2s ease; }
  .hint.gone { opacity:0; }
</style>
</head>
<body>
<canvas id="c" aria-label="A three-dimensional sitting cat made entirely of the letters of the name Madilyn, which gather out of scattered letters. Drag to turn it."></canvas>
<div class="hint" id="hint">Drag to turn the cat. Click or tap to scatter it and watch it form again.</div>
<script>
(function(){
  const cv = document.getElementById('c'), ctx = cv.getContext('2d');
  const tc = document.createElement('canvas'), tx = tc.getContext('2d');
  const NAME = 'madilyn', NL = NAME.length;
  const reduce = matchMedia('(prefers-reduced-motion: reduce)').matches;
  const NP = 12, NB = 16; // 0-11 pink shades, 12 gold, 13 cream, 14 hot pink, 15 pale pink
  const GW = 24, GH = 30, DUR = 1800;
  const LX = -0.4, LY = 0.5, LZ = -0.77; // light from upper left, toward the viewer
  let W, H, dpr, S, fs, D, CH, pts = [], petals = [], seed = 7, startT = null, lastT = 0, raf;
  let yaw = Math.PI + 0.5, pitch = 0.16, zoom = 1, top = 1, cyH = 1, atlas, dragging = null, moved = 0;
  const hint = document.getElementById('hint');

  function rng(a){ return function(){ a|=0; a=a+0x6D2B79F5|0; let t=Math.imul(a^a>>>15,1|a); t=t+Math.imul(t^t>>>7,61|t)^t; return ((t^t>>>14)>>>0)/4294967296; }; }
  const clamp = (v,a,b) => Math.max(a, Math.min(b, v));

  function makeAtlas(){
    atlas = document.createElement('canvas'); atlas.width = GW*NL; atlas.height = GH*NB;
    const a = atlas.getContext('2d');
    a.font = '22px ui-monospace, Menlo, Consolas, monospace'; a.textAlign = 'center'; a.textBaseline = 'middle';
    const fixed = ['rgb(255,226,120)','rgb(255,246,236)','rgb(255,70,140)','rgb(255,205,228)'];
    for (let b=0;b<NB;b++){
      a.fillStyle = b < NP ? 'hsl(' + (328+b*1.6) + ',90%,' + (34+b*4.6) + '%)' : fixed[b-NP];
      for (let l=0;l<NL;l++) a.fillText(NAME[l], l*GW+GW/2, b*GH+GH/2);
    }
  }

  function build(){
    const r = rng(seed);
    W = innerWidth; H = innerHeight; dpr = Math.min(devicePixelRatio||1, 2);
    cv.width = tc.width = Math.round(W*dpr); cv.height = tc.height = Math.round(H*dpr);
    ctx.setTransform(dpr,0,0,dpr,0,0); tx.setTransform(dpr,0,0,dpr,0,0);
    S = Math.min(W*1.1, H*1.15); fs = clamp(W/105, 7, 12); D = S*1.7; CH = S*0.58;
    const pf = W < 700 ? 0.75 : 1;
    const df = clamp(Math.pow((S/fs)/90, 2), 0.5, 2)*pf;
    const cnt = n => Math.max(4, Math.round(n*df));
    pts = [];

    const norm = v => { const l = Math.hypot(v[0],v[1],v[2])||1; return [v[0]/l,v[1]/l,v[2]/l]; };
    const cross = (a,b) => [a[1]*b[2]-a[2]*b[1], a[2]*b[0]-a[0]*b[2], a[0]*b[1]-a[1]*b[0]];

    // one letter in the cat: position, surface normal, fixed colour bucket (or -1 to shade), appear time
    function add(x,y,z,n,fb,a,birth,tw,eye){
      const R = S*(0.45+r()*0.5), th = r()*6.283, ph = Math.acos(2*r()-1);
      pts.push({ x,y,z, nx:n[0], ny:n[1], nz:n[2], fb, a, b:birth, tw, eye:!!eye,
        l:(r()*NL)|0, nv:(r()-.5)*2.4, ph:r()*6.283,
        sx:Math.sin(ph)*Math.cos(th)*R, sy:Math.cos(ph)*R*0.8 + S*0.15, sz:Math.sin(ph)*Math.sin(th)*R });
    }
    const born = (y) => 200 + clamp(y/CH,0,1)*2300 + r()*1500;

    function ell(cx,cy,cz,rx,ry,rz,n,tw){
      for (let i=0;i<cnt(n);i++){
        const th = r()*6.283, ph = Math.acos(2*r()-1);
        const ux = Math.sin(ph)*Math.cos(th), uy = Math.cos(ph), uz = Math.sin(ph)*Math.sin(th);
        const s = 0.9 + r()*0.1;
        const y = cy+uy*ry*s;
        add(cx+ux*rx*s, y, cz+uz*rz*s, norm([ux/rx,uy/ry,uz/rz]), -1, 0.7+r()*0.3, born(y), tw||0);
      }
    }
    function tube(p0,p1,r0,r1,n,tw){
      const ax = [p1[0]-p0[0],p1[1]-p0[1],p1[2]-p0[2]];
      const dr = norm(ax), h = Math.abs(dr[1]) < 0.9 ? [0,1,0] : [1,0,0];
      const u = norm(cross(dr,h)), v = cross(dr,u);
      for (let i=0;i<cnt(n);i++){
        const t = r(), a = r()*6.283, rad = r0+(r1-r0)*t, c = Math.cos(a), s = Math.sin(a);
        const nn = [u[0]*c+v[0]*s, u[1]*c+v[1]*s, u[2]*c+v[2]*s];
        const y = p0[1]+ax[1]*t + nn[1]*rad;
        add(p0[0]+ax[0]*t+nn[0]*rad, y, p0[2]+ax[2]*t+nn[2]*rad, nn, -1, 0.7+r()*0.3, born(y), tw||0);
      }
    }
    const h = CH;
    ell(0, 0.28*h, -0.03*h, 0.25*h, 0.30*h, 0.23*h, 4300);          // body
    ell(0, 0.38*h, 0.08*h, 0.18*h, 0.22*h, 0.14*h, 900);           // chest
    for (const s of [-1,1]){
      ell(s*0.19*h, 0.15*h, -0.04*h, 0.13*h, 0.15*h, 0.21*h, 1100);   // haunch
      tube([s*0.09*h,0.02*h,0.13*h],[s*0.09*h,0.42*h,0.13*h],0.05*h,0.05*h,520); // front leg
      ell(s*0.09*h, 0.025*h, 0.19*h, 0.065*h, 0.03*h, 0.085*h, 260); // paw
      tube([s*0.125*h,0.86*h,0.04*h],[s*0.17*h,1.04*h,0.03*h],0.075*h,0.004*h,420); // ear
    }
    ell(0, 0.72*h, 0.06*h, 0.22*h, 0.185*h, 0.2*h, 3500);           // head
    for (let i=0;i<14;i++){                                          // tail: a curl up the right side
      const t0 = i/14, t1 = (i+1)/14, P = t => [0.14*h+0.34*h*Math.sin(t*3), 0.04*h+0.72*h*t, -0.22*h-0.06*h*t];
      tube(P(t0), P(t1), (0.052-0.022*t0)*h, (0.052-0.022*t1)*h, 90, t1*t1*0.09*h);
    }
    // eyes, nose, whiskers keep their own colours
    for (const s of [-1,1]){
      for (let i=0;i<cnt(70);i++){
        const th = r()*6.283, ph = Math.acos(2*r()-1), q = 0.028*h;
        add(s*0.075*h + Math.sin(ph)*Math.cos(th)*q, 0.75*h + Math.cos(ph)*q*1.2, 0.25*h + Math.sin(ph)*Math.sin(th)*q*0.6, [0,0,1], i%3 ? 12 : 13, 1, 4200+r()*800, 0, true);
      }
      for (let w=0; w<3; w++) for (let i=0;i<cnt(34);i++){
        const t = r();
        add(s*(0.09+0.25*t)*h, 0.675*h + (w-1)*0.045*h*t, (0.245-0.045*t)*h, [0,0,1], 15, 0.8, 4000+r()*900, 0);
      }
    }
    for (let i=0;i<cnt(45);i++){
      const th = r()*6.283, ph = Math.acos(2*r()-1), q = 0.017*h;
      add(Math.sin(ph)*Math.cos(th)*q, 0.688*h + Math.cos(ph)*q*0.8, 0.262*h + Math.sin(ph)*Math.sin(th)*q, [0,0,1], 14, 1, 4000+r()*600, 0);
    }
    // letters scattered on the ground around the cat
    for (let i=0;i<cnt(700);i++){
      const a = r()*6.283, rad = Math.sqrt(r())*S*0.5;
      add(Math.cos(a)*rad, r()*3, Math.sin(a)*rad, [0,1,0], (r()*7)|0, 0.4+r()*0.4, 4500+r()*3000, 0);
    }
    top = 1; for (const p of pts) if (p.y > top) top = p.y;
    cyH = top*0.46;
    petals = [];
    for (let i=0;i<Math.round(140*pf);i++) petals.push(spawn(r, true));
    petals._r = r;
  }

  function spawn(r, any){
    const a = r()*6.283, rad = Math.sqrt(r())*S*0.45;
    return { x:Math.cos(a)*rad, z:Math.sin(a)*rad, y: top*(any ? 0.05+r()*1.1 : 0.9+r()*0.4),
             vy:0.25+r()*0.5, ph:r()*6.283, g:((r()*NP)|0)*NL+((r()*NL)|0), s:0.8+r()*0.5 };
  }

  function draw(t, el){
    tx.clearRect(0,0,W,H);
    const cY = Math.cos(yaw), sY = Math.sin(yaw), cP = Math.cos(pitch), sP = Math.sin(pitch);
    const ox = W/2, oy = H*0.6, F = D*zoom, near = D - S*0.5;
    const blink = (t % 4600) < 150;
    const plot = (x,y,z,g,alpha,size) => {
      const x1 = x*cY + z*sY, z1 = -x*sY + z*cY, y1 = y - cyH;
      const y2 = y1*cP - z1*sP, z2 = y1*sP + z1*cP + D, sc = F/z2;
      tx.globalAlpha = alpha*clamp(1.2 - (z2-near)/S*0.6, 0.2, 1);
      const dw = fs*0.8*sc*size, dh = fs*sc*size;
      tx.drawImage(atlas, (g%NL)*GW, ((g/NL)|0)*GH, GW, GH, ox + x1*sc - dw/2, oy - y2*sc - dh/2, dw, dh);
    };
    const breathe = 1 + 0.012*Math.sin(t*0.0016);
    for (const p of pts){
      const k0 = (el - p.b)/DUR; if (k0 <= 0) continue;
      const k = k0 >= 1 ? 1 : 1 - Math.pow(1-k0, 3), m = 1 - k;
      let x = p.x + p.sx*m, y = p.y*breathe + p.sy*m, z = p.z + p.sz*m;
      if (p.tw) x += Math.sin(t*0.0021 + p.y*0.006)*p.tw;
      let g;
      if (p.fb >= 0) g = p.fb*NL + p.l;
      else {
        const z1 = -p.nx*sY + p.nz*cY, nx = p.nx*cY + p.nz*sY, ny = p.ny*cP - z1*sP, nz = p.ny*sP + z1*cP;
        const lv = ((nx*LX + ny*LY + nz*LZ)*0.5 + 0.5)*11 + p.nv;
        g = (lv < 0 ? 0 : lv > 11 ? 11 : lv|0)*NL + p.l;
      }
      let a = p.a*(0.84+0.16*Math.sin(t*0.002+p.ph))*Math.min(1, k*2);
      if (p.eye && blink && k === 1) a *= 0.06;
      plot(x, y, z, g, a, 1);
    }
    if (!reduce){
      const f = clamp((el-5500)/2500, 0, 1), wind = Math.sin(t*0.0007)*0.6;
      for (const q of petals){
        q.y -= q.vy; q.x += Math.sin(t*0.0014+q.ph)*0.5 + wind*1.2; q.z += Math.cos(t*0.0011+q.ph)*0.4;
        if (q.y < 0) Object.assign(q, spawn(petals._r, false));
        plot(q.x, q.y, q.z, q.g, clamp(q.y/50+0.2,0,1)*0.8*f, q.s);
      }
    }
    tx.globalAlpha = 1;

    ctx.globalCompositeOperation = 'source-over';
    ctx.fillStyle = '#000'; ctx.fillRect(0,0,W,H);
    const gz = -cyH*sP + D, gs = F/gz, gy = oy + cyH*cP*gs, gr = S*0.5*gs;
    ctx.save(); ctx.translate(ox,gy); ctx.scale(1, Math.max(0.12, Math.sin(pitch+0.12)));
    const g = ctx.createRadialGradient(0,0,0,0,0,gr);
    g.addColorStop(0,'rgba(255,70,150,.34)'); g.addColorStop(0.5,'rgba(200,50,160,.1)'); g.addColorStop(1,'rgba(200,50,160,0)');
    ctx.fillStyle = g; ctx.fillRect(-gr,-gr,gr*2,gr*2); ctx.restore();
    ctx.globalCompositeOperation = 'lighter';
    ctx.filter = 'blur(8px)'; ctx.drawImage(tc,0,0,W,H);
    ctx.filter = 'blur(2px)'; ctx.globalAlpha = .45; ctx.drawImage(tc,0,0,W,H);
    ctx.filter = 'none'; ctx.globalAlpha = 1; ctx.drawImage(tc,0,0,W,H);
    ctx.globalCompositeOperation = 'source-over';
  }

  function loop(t){
    if (startT === null) startT = t;
    const dt = Math.min(50, t - (lastT || t)); lastT = t;
    if (!dragging) yaw += dt*0.00032;
    draw(t, t - startT);
    raf = requestAnimationFrame(loop);
  }
  function start(){ cancelAnimationFrame(raf); startT = null; lastT = 0; build(); if (reduce) draw(0, 1e6); else raf = requestAnimationFrame(loop); }
  function redrawStill(){ if (reduce) draw(0, 1e6); }

  cv.addEventListener('pointerdown', e => { dragging = {x:e.clientX, y:e.clientY}; moved = 0; cv.setPointerCapture(e.pointerId); cv.classList.add('drag'); });
  cv.addEventListener('pointermove', e => {
    if (!dragging) return;
    const dx = e.clientX - dragging.x, dy = e.clientY - dragging.y; moved += Math.abs(dx)+Math.abs(dy);
    yaw += dx*0.008; pitch = clamp(pitch + dy*0.004, -0.15, 0.7);
    dragging.x = e.clientX; dragging.y = e.clientY; redrawStill();
  });
  cv.addEventListener('pointerup', () => {
    if (!dragging) return;
    dragging = null; cv.classList.remove('drag');
    if (moved < 6){ seed = (seed*7 + 13) % 100000; start(); hint.classList.add('gone'); }
  });
  cv.addEventListener('pointercancel', () => { dragging = null; cv.classList.remove('drag'); });
  cv.addEventListener('wheel', e => { e.preventDefault(); zoom = clamp(zoom*(e.deltaY > 0 ? 0.94 : 1.06), 0.6, 2); redrawStill(); }, {passive:false});
  let rz; addEventListener('resize', () => { clearTimeout(rz); rz = setTimeout(start, 200); });
  setTimeout(() => hint.classList.add('gone'), 10000);
  makeAtlas(); start();
})();
</script>
</body>
</html>
'@

$dir  = Join-Path $env:TEMP 'madilyn-cat'
New-Item -ItemType Directory -Force -Path $dir | Out-Null
$file = Join-Path $dir 'index.html'
[System.IO.File]::WriteAllText($file, $html, (New-Object System.Text.UTF8Encoding($false)))

$uri  = ([System.Uri]$file).AbsoluteUri
$edge = Get-Command msedge -ErrorAction SilentlyContinue
if (-not $edge) {
  $p = "${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe"
  if (Test-Path $p) { $edge = $p }
}
if ($edge) { Start-Process $edge "--app=$uri --window-size=1100,800" }
else       { Start-Process $uri }
