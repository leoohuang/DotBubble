#!/usr/bin/env python3
"""Build README art from fictional native app renders. Optional dependency: Pillow."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont, ImageFilter
import math

ROOT = Path(__file__).resolve().parents[1]
DOC = ROOT / "docs"
OUT = DOC / "readme"
OUT.mkdir(exist_ok=True)
FONT_DIR = Path("/System/Library/Fonts")
REG = FONT_DIR / "HelveticaNeue.ttc"
BOLD = FONT_DIR / "Supplemental" / "Arial Bold.ttf"
def font(size, bold=False):
    for f in ([BOLD, REG] if bold else [REG, BOLD]):
        try: return ImageFont.truetype(str(f),size)
        except OSError: pass
    return ImageFont.load_default(size=size)
def text(d,pos,value,size=20,color="#e8f4ed",bold=False,anchor=None):
    d.text(pos,value,font=font(size,bold),fill=color,anchor=anchor)
def rounded(d,box,r,fill,outline=None,width=1):
    d.rounded_rectangle(box,r,fill=fill,outline=outline,width=width)
def asset(name,width=None):
    im=Image.open(DOC / name).convert("RGBA")
    if width:
        im=im.resize((width,round(im.height*width/im.width)),Image.Resampling.LANCZOS)
    return im
def paste(base,im,x,y,alpha=1.0):
    if alpha < 1:
        im=im.copy(); im.putalpha(im.getchannel("A").point(lambda v:round(v*alpha)))
    base.alpha_composite(im,(round(x),round(y)))
def gradient(w,h):
    im=Image.new("RGB",(w,h)); px=im.load()
    for y in range(h):
        for x in range(w):
            glow=math.exp(-(((x-w*.77)/(w*.47))**2+((y-h*.53)/(h*.75))**2)*2)
            warm=(1-y/h)*.3
            px[x,y]=(int(11+14*glow+3*warm),int(19+29*glow+4*warm),int(21+23*glow+3*warm))
    return im.convert("RGBA")
def label(d,x,y,caption):
    text(d,(x,y),caption,15,"#8acbb1",True)
def mock_desktop(base,box,small=False):
    """Fictional unobtrusive work area; actual DotBubble UI is composited on top."""
    d=ImageDraw.Draw(base)
    x0,y0,x1,y1=box
    rounded(d,box,28 if not small else 19,"#101a1a","#36534b",2)
    d.line((x0+1,y0+47,x1-1,y0+47),fill="#213832",width=1)
    for i,c in enumerate(("#e09281","#d1b56c","#8fcb99")):
        d.ellipse((x0+20+i*19,y0+20,x0+30+i*19,y0+30),fill=c)
    text(d,(x0+101,y0+25),"Your desktop",15,"#80948c",anchor="lm")
    # Quiet neutral workload blocks, no actual personal window content.
    rounded(d,(x0+24,y0+69,x0+149,y1-24),12,"#182624")
    for j,w in enumerate((70,88,58,77)):
        rounded(d,(x0+41,y0+91+j*31,x0+41+w,y0+99+j*31),4,"#30453f")
    text(d,(x0+176,y0+83),"Focus time",19,"#d4e4dc",True)
    for j,width in enumerate((238,174,225,164)):
        rounded(d,(x0+176,y0+124+j*27,min(x0+176+width,x1-32),y0+130+j*27),3,"#2c413a")
    rounded(d,(x0+176,y0+253,x1-30,y1-25),13,"#152321")
def hero():
    W,H=1440,626
    im=gradient(W,H); d=ImageDraw.Draw(im)
    # Fine framing rules and understated brand label.
    rounded(d,(22,22,W-22,H-22),35,None,"#2b453d",2)
    dot=asset("orb.png",82); paste(im,dot,71,62)
    d=ImageDraw.Draw(im)
    text(d,(158,105),"DOTBUBBLE / NATIVE MACOS",19,"#a4d5bd",True,anchor="lm")
    text(d,(84,185),"DotBubble",101,"#eff8f2",True)
    text(d,(90,306),"A little company",43,"#b7f4d0",True)
    text(d,(90,361),"for your desktop.",43,"#b7f4d0",True)
    text(d,(92,442),"A small robot that nudges you",25,"#b4c6be")
    text(d,(92,477),"when it matters.",25,"#b4c6be")
    # Small metadata pills.
    x=91
    for label_text in ["48pt orb","Local-first","No API key"]:
        w=round(d.textlength(label_text,font=font(17,True))+36)
        rounded(d,(x,538,x+w,576),19,"#1e322b","#39574a")
        text(d,(x+w/2,557),label_text,17,"#c0e8d1",True,anchor="mm");x+=w+9
    # Actual native rendered speech, placed over an illustrative desktop.
    mock_desktop(im,(736,109,1358,518))
    d=ImageDraw.Draw(im)
    # speech.png includes the real app's rendered chat bubble and companion.
    speech=asset("speech-en.png",568)
    paste(im,speech,773,342)
    d=ImageDraw.Draw(im)
    text(d,(1047,555),"A moment of presence, not another window.",17,"#9abbad",anchor="mm")
    im.convert("RGB").save(OUT/"hero.png",optimize=True)

def demo():
    W,H=1000,545
    base=gradient(W,H)
    mock_desktop(base,(37,65,963,495),True)
    d=ImageDraw.Draw(base)
    text(d,(46,22),"THE DESKTOP EXPERIENCE",15,"#a5e8c1",True)
    text(d,(953,22),"ILLUSTRATIVE DEMO · FICTIONAL DATA",13,"#819d92",anchor="ra")
    orb=asset("orb.png",82)
    speech=asset("speech-en.png",425)
    detail=asset("card.png",315)
    # Scale the orb by the matching proportion in the speech image.
    idle=asset("orb.png",80)
    frames=[]; durations=[]
    specs=[
        (0,"01 / IDLE","A small companion, out of the way."),
        (1,"02 / SPEAK","A short nudge appears and disappears."),
        (2,"03 / OPEN","Click to see the details and act."),
        (0,"01 / IDLE","Back to your work.")
    ]
    def frame(stage,alpha=1.0):
        mode,caption,sub=specs[stage]
        im=base.copy()
        if mode==0:
            paste(im,idle,853,395)
        elif mode==1:
            paste(im,speech,507,343,alpha)
        else:
            paste(im,idle,853,395)
            paste(im,detail,602,112,alpha)
        d=ImageDraw.Draw(im)
        rounded(d,(60,393,418,463),12,"#172b24","#345849")
        text(d,(77,408),caption,13,"#95e0b7",True)
        text(d,(77,434),sub,15,"#e3f0e9")
        return im.convert("RGB")
    # A quiet, readable loop; fade only the in-context illustrative stage.
    for index,hold in [(0,1550),(1,2450),(2,2500),(3,1350)]:
        if index in (1,2):
            for alpha in (.25,.5,.75,1.0):
                frames.append(frame(index,alpha));durations.append(75)
        frames.append(frame(index));durations.append(hold)
    # shared adaptive palette reduces size and avoids color flicker.
    palette=frames[0].quantize(colors=256,method=Image.Quantize.MEDIANCUT)
    quantized=[x.quantize(palette=palette,dither=Image.Dither.FLOYDSTEINBERG) for x in frames]
    quantized[0].save(OUT/"desktop-demo.gif",save_all=True,append_images=quantized[1:],duration=durations,loop=0,optimize=True,disposal=2)
    frame(1).save(OUT/"desktop-demo-still.png",optimize=True)
    # Contact sheet for visual QA, not included in the repository.
    sheet=Image.new("RGB",(1000,1090))
    sheet.paste(frame(1),(0,0));sheet.paste(frame(2),(0,545))
    sheet.save("/tmp/dotbubble-readme-qa.png")
if __name__=="__main__":
    hero();demo()
