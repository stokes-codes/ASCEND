from PIL import Image, ImageDraw, ImageFilter, ImageEnhance, ImageFont
import math, os
src=Image.open('source.jpg').convert('RGB')
cols=[(35,315),(345,625),(655,935),(962,1245)]; rows=[(40,325),(362,650)]
names=['flame','frost','lightning','basic','dodge','parry','block','sweep']
S=512; INSET=10
os.makedirs('png',exist_ok=True)
def crop(i):
    (x0,x1)=cols[i%4]; (y0,y1)=rows[i//4]
    name=names[i]
    # Flame tips sit in the top of the cell. Keep that edge instead of a centered square crop.
    top = 0 if name=='flame' else INSET
    c=src.crop((x0+INSET,y0+top,x1-INSET,y1-INSET))
    w,h=c.size; m=min(w,h)
    left=(w-m)//2
    top_cut=0 if name=='flame' else (h-m)//2
    c=c.crop((left, top_cut, left+m, top_cut+m))
    art=c.resize((S,S),Image.LANCZOS)
    if name=='dodge':
        # Lift the cloak off the dark ground so the silhouette holds at 48px.
        art=ImageEnhance.Brightness(art).enhance(1.22)
        art=ImageEnhance.Contrast(art).enhance(1.12)
    return art
def octo(s,cut,pad=0):
    a=pad;b=s-pad;c=cut
    return [(a+c,a),(b-c,a),(b,a+c),(b,b-c),(b-c,b),(a+c,b),(a,b-c),(a,a+c)]
def mask(s,cut,pad):
    m=Image.new('L',(s,s),0); ImageDraw.Draw(m).polygon(octo(s,cut,pad),fill=255); return m
def frame(art,state):
    out=Image.new('RGBA',(S,S),(0,0,0,0))
    # outer iron bezel
    bez=Image.new('RGBA',(S,S)); d=ImageDraw.Draw(bez)
    d.polygon(octo(S,70,4),fill=(46,44,48,255))
    d.polygon(octo(S,64,14),fill=(28,26,30,255))
    # bevel highlight top-left / shadow bottom-right
    hl=Image.new('L',(S,S),0); ImageDraw.Draw(hl).line(octo(S,70,6)[6:]+octo(S,70,6)[:3],fill=150,width=4)
    bez.paste((150,144,138,255),(0,0),hl)
    sh=Image.new('L',(S,S),0); ImageDraw.Draw(sh).line(octo(S,70,6)[2:7],fill=200,width=4)
    bez.paste((12,11,13,255),(0,0),sh)
    # chips on bezel
    for (x,y) in [(150,8),(470,300),(60,420),(330,500)]:
        d.polygon([(x,y),(x+10,y+4),(x+4,y+9)],fill=(20,19,21,255))
    out.alpha_composite(bez)
    a=art.copy()
    if state=='cooldown':
        a=ImageEnhance.Color(a).enhance(0.18); a=ImageEnhance.Brightness(a).enhance(0.62)
    if state=='locked':
        a=ImageEnhance.Color(a).enhance(0.1); a=ImageEnhance.Brightness(a).enhance(0.38)
    a=a.convert('RGBA')
    inner=mask(S,58,24)
    # vignette
    vig=Image.new('L',(S,S),0); ImageDraw.Draw(vig).ellipse((-60,-60,S+60,S+60),fill=255); vig=vig.filter(ImageFilter.GaussianBlur(60))
    dark=Image.new('RGBA',(S,S),(8,7,9,255)); a=Image.composite(a,dark,vig)
    if state=='cooldown':
        # Darker remaining wedge and a brighter leading edge so the sweep reads at HUD size.
        sw=Image.new('L',(S,S),0); ImageDraw.Draw(sw).pieslice((-200,-200,S+200,S+200),-90,-90+216,fill=215)
        a=Image.composite(Image.new('RGBA',(S,S),(4,4,6,255)),a,sw)
        edge=ImageDraw.Draw(a)
        end=(S//2+int(400*math.cos(math.radians(126))), S//2+int(400*math.sin(math.radians(126))))
        edge.line([(S//2,S//2), end], fill=(232,214,186,255), width=5)
        edge.line([(S//2, 28), (S//2, S//2)], fill=(232,214,186,220), width=3)
    out.paste(a,(0,0),inner)
    d=ImageDraw.Draw(out)
    # inner lip
    d.line(octo(S,58,24)+[octo(S,58,24)[0]],fill=(10,9,11,255),width=5)
    if state=='ready':
        rim=Image.new('RGBA',(S,S),(0,0,0,0)); ImageDraw.Draw(rim).line(octo(S,58,26)+[octo(S,58,26)[0]],fill=(214,120,52,255),width=4)
        glow=rim.filter(ImageFilter.GaussianBlur(6)); out.alpha_composite(glow); out.alpha_composite(rim)
    if state=='locked':
        # iron strap across with rivets and chain links
        strap=Image.new('RGBA',(S,S),(0,0,0,0)); sd=ImageDraw.Draw(strap)
        sd.rectangle((0,S//2-34,S,S//2+34),fill=(52,50,54,255)); sd.line([(0,S//2-34),(S,S//2-34)],fill=(120,114,108,255),width=3); sd.line([(0,S//2+34),(S,S//2+34)],fill=(14,13,15,255),width=4)
        for x in (70,S-70):
            sd.ellipse((x-12,S//2-12,x+12,S//2+12),fill=(96,92,88,255),outline=(20,19,21,255),width=3)
        # seal plate
        sd.polygon([(S//2,S//2-58),(S//2+46,S//2),(S//2,S//2+58),(S//2-46,S//2)],fill=(36,34,38,255),outline=(140,132,122,255))
        sd.rectangle((S//2-12,S//2-6,S//2+12,S//2+20),fill=(110,104,98,255)); sd.arc((S//2-12,S//2-26,S//2+12,S//2+6),180,360,fill=(110,104,98,255),width=6)
        m=mask(S,64,14); out.paste(strap,(0,0),Image.composite(strap.split()[3],Image.new('L',(S,S),0),m))
    return out
states=['ready','cooldown','locked']
tiles={}
for i,n in enumerate(names):
    art=crop(i)
    for s in states:
        t=frame(art,s); t.save(f'png/{n}_{s}_512.png'); t.resize((256,256),Image.LANCZOS).save(f'png/{n}_{s}_256.png'); tiles[(n,s)]=t
# preview sheet
L,M=128,48; pad=18; labw=120
W=labw+3*(L+pad)+4*(M+pad)+pad; H=80+len(names)*(L+pad)+pad
sheet=Image.new('RGB',(W,H),(10,9,12)); d=ImageDraw.Draw(sheet)
try: f=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf',16); fs=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',11)
except: f=fs=ImageFont.load_default()
d.text((pad,14),'ASCEND  ·  Power activation icons  ·  revision 3 (painted)',fill=(230,222,208),font=f)
hdr=['Ready','Cooldown','Locked','Ready 48','CD 48','Lock 48','Gray 48']
x=labw
for j,h in enumerate(hdr):
    w=L if j<3 else M; d.text((x,52),h,fill=(200,150,90),font=fs); x+=w+pad
for r,n in enumerate(names):
    y=80+r*(L+pad); d.text((pad,y+L//2-8),n.capitalize(),fill=(230,222,208),font=f)
    x=labw
    for s in states:
        sheet.paste(tiles[(n,s)].resize((L,L),Image.LANCZOS),(x,y),tiles[(n,s)].resize((L,L),Image.LANCZOS)); x+=L+pad
    for s in states+['gray']:
        t=tiles[(n,'ready' if s=='gray' else s)].resize((M,M),Image.LANCZOS)
        if s=='gray': t=Image.merge('RGBA',(*[t.convert('L')]*3,t.split()[3]))
        sheet.paste(t,(x,y+(L-M)//2),t); x+=M+pad
sheet.save('preview-sheet-rev3.png'); print(sheet.size)
