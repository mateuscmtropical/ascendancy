"""Generate both original wolves with python tools_src/build_wolf.py (NumPy and Pillow).
All dimensions in metres. Run Godot import and bake_creature_arts after a rig change.
"""
from pathlib import Path
from math import hypot


from wolf_motion import Rig, CLIPS, GAITS
from wolf_skin import Skin

ROOT = Path(__file__).resolve().parents[1]
INK = (.018, .016, .023)
SNOW = (.99, .97, .93)
SMOKE = (.19, .21, .25)


def build(grey=False):
    rig = Rig()
    skin = Skin(rig)
    loft = skin.loft
    dark, coat, light = ((.034, .055, .104), (.21, .31, .43), (.65, .79, .88)) if grey else (
        (.048, .043, .062), (.36, .275, .25), (.85, .74, .61))

    russet = (.36, .52, .68) if grey else (.51, .29, .18)
    eyes = (.1, .75, 1.) if grey else (1., .53, .033)

    def mask(u, v):
        # A pale split blaze separates the dark brows.
        return coat if v > .97 else dark if v > .1 else russet if v > -.35 else SNOW

    def mantle(u, v):
        return dark if v > .48 else coat if v > -.17 else russet if v > -.52 else SNOW

    def bib(u, v):
        return SNOW if v > .62 else light if v > .22 else coat if v > -.52 else dark

    def patch(center, radii, bone, tint, n=8, slope=0):
        x, y, z = center
        a, b, c = radii
        loft([(x, y+b*t, z+b*t*slope, a*r, c*r, bone, tint)
              for t, r in [(1, .3), (0, 1), (-1, .32)]], n, True)

    hips, chest, neck, head = "hips", "chest", "neck", "head"
    # Haunch, short loin, barrel and keel.
    loft([(0, y, z, w, h, bone, mantle) for z, y, w, h, bone in [
        (-.386,.51,.052,.07,hips),(-.34,.506,.112,.12,hips),(-.26,.51,.135,.14,hips),
        (-.16,.514,.12,.135,(hips,"spine",.45)),(-.08,.518,.103,.114,"spine"),
        (.01,.5,.121,.151,("spine",chest,.4)),(.112,.491,.148,.209,chest),
        (.21,.506,.156,.218,chest),(.29,.501,.132,.178,chest),(.37,.53,.065,.104,chest)]],12)
    loft([(0,y,z,w,d,b,bib) for y,z,w,d,b in [
        (.745,.355,.083,.082,head),(.702,.325,.133,.137,(neck,head,.45)),
        (.675,.265,.175,.193,neck),(.575,.25,.174,.203,(chest,neck,.55)),
        (.49,.25,.148,.17,chest),(.39,.266,.126,.137,chest),(.291,.278,.026,.033,chest)]],12,True)

    # Head: bridge recedes below the brow, black lip, articulated lower jaw.
    loft([(0,y,z,w,h,head,mask if z<.55 else bib) for z,y,w,h in [
        (.317,.677,.078,.091),(.38,.681,.131,.126),(.438,.681,.143,.124),
        (.492,.68,.133,.109),(.536,.665,.098,.085),(.566,.652,.075,.062),
        (.625,.649,.062,.052),(.672,.646,.047,.043)]],12)
    patch((0,.655,.67),(.051,.031,.036),head,INK,12,.3)
    patch((0,.603,.581),(.072,.014,.096),head,INK,12)
    loft([(0,y,z,w,h,"jaw",SNOW if z>.56 else light) for z,y,w,h in [
        (.428,.606,.091,.059),(.51,.587,.082,.041),(.59,.583,.057,.025),
        (.65,.585,.046,.021),(.67,.589,.025,.01)]],10)
    patch((0,.604,.567),(.055,.008,.068),"jaw",(.34,.067,.079))
    for side, suffix in [(1,".L"),(-1,".R")]:
        def tuft(x,y,z,dx,dy,dz,w,b,tint):
            start = len(skin.points)
            loft([(side*(x+dx*t),y+dy*t,z+dz*t,w*r,w*r*.83,b,tint)
                  for t,r in [(0,.61),(.28,1),(1,0)]],5,True,pointed=True,buried=True)
            # Tilt each ring with the lock. A flat section collapses to a blade on the nape.
            length = hypot(dy,dz)
            for k, point in enumerate(skin.points[start:-1]):
                t = .28 if k>=5 else 0
                offset = point[2]-z-dz*t
                point[1] += dz/length*offset
                point[2] = z+dz*t-dy/length*offset

        # Ears and recessed warm inner pinnae.
        for inset, color in [(False,dark),(True,(.36,.19,.19))]:
            loft([(side*x,y,z+(.038 if inset else 0),w*(.62 if inset else 1),
                   d*(.34 if inset else 1),head,color) for x,y,z,w,d in [
                (.115,.883 if inset else .913,.362,.004,.004),(.112,.839,.39,.044,.03),
                (.092,.775,.409,.067,.048),(.078,.733,.404,.061,.044)]],7,True)
        # Angled eye sockets, amber iris and catchlight on the front planes of the mask.
        # Wrap the outer corner back around the cheek, rising towards the temple.
        for x,y,z,w,h,d,col in [
            (.081,.702,.523,.04,.022,.024,INK),(.081,.702,.542,.021,.012,.011,eyes),
            (.08,.702,.551,.008,.011,.005,INK),(.075,.708,.559,.004,.004,.003,SNOW),
            (.08,.726,.516,.041,.012,.023,russet)]:
            first = len(skin.points)
            patch((x*side,y,z),(w,h,d),head,col,4 if w < .01 else 6,-.35)
            for point in skin.points[first:]:
                outward = point[0]*side-x
                point[1] += .39*outward
                point[2] -= .78*outward
        tuft(.048,.611,.622,0,-.038,-.005,.013,head,SNOW)
        tuft(.056,.611,.575,0,-.025,-.006,.008,head,SNOW)
        tuft(.087,.716,.426,.073,-.054,-.133,.044,head,dark)
        tuft(.108,.693,.447,.087,-.045,-.118,.05,head,russet)
        tuft(.118,.714,.445,.068,-.094,-.09,.054,head,coat)
        tuft(.108,.666,.47,.075,-.09,-.098,.052,head,SNOW)
        tuft(.089,.647,.449,.064,-.137,-.085,.062,head,light)
        for i in range(3):
            tuft(.105,.689-i*.06,.287,.069+i*.011,-.078-.04*i,-.204+i*.03,
                 .077,neck if i==0 else chest,[dark,coat,russet][i])
        # The ruff sweeps back from the nape and breaks the shoulders' outline.
        tuft(.062,.721,.324,.038,-.03,-.215,.067,neck,dark)
        tuft(.032,.695,.234,.025,-.017,-.188,.071,(neck,chest,.6),coat)
        tuft(.124,.597,.374,.045,-.167,-.054,.054,chest,light)
        tuft(.142,.532,.31,.033,-.139,-.045,.046,chest,russet)
        tuft(.11,.532,-.246,.042,-.12,-.111,.046,("thigh"+suffix,hips,.32),coat)
        tuft(.062,.525,.39,.016,-.153,-.028,.05,chest,SNOW)
        tuft(.075,.629,-.265,.049,-.139,-.132,.054,hips,coat)

        for front in (True,False):
            upper, lower, ankle, foot = rig.leg(front,suffix)
            body = chest if front else hips
            # Blend across a joint with the adjacent rings only, never across limbs.
            rings = [
                (.642,.193,.025,.046,body),(.563,.217,.071,.11,(body,upper,.55)),
                (.487,.198,.078,.104,upper),(.417,.152,.067,.086,upper),
                (.355,.115,.052,.061,(upper,lower,.5)),(.307,.146,.046,.05,lower),
                (.224,.19,.037,.039,lower),(.144,.231,.035,.037,(lower,ankle,.57)),
                (.098,.244,.034,.036,ankle),(.044,.26,.034,.036,ankle)] if front else [
                (.633,-.25,.021,.04,body),(.557,-.26,.067,.107,(body,upper,.5)),
                (.479,-.234,.087,.138,upper),(.386,-.163,.081,.107,upper),
                (.343,-.13,.058,.074,(upper,lower,.5)),(.305,-.177,.049,.069,lower),
                (.253,-.265,.036,.058,lower),(.203,-.335,.033,.04,(lower,ankle,.52)),
                (.136,-.319,.032,.034,ankle),(.045,-.296,.032,.033,ankle)]
            loft([(side*(.069 if b==body else .108),y,z,w,d,b,
                   dark if y>.6 else coat if y>.34 else russet if y>.23 else light if y>.12 else SNOW)
                  for y,z,w,d,b in rings],8,True,buried=True)
            z = rig.rest[foot][2]
            patch((side*.108,.039,z+.021),(.051,.039,.069),foot,SNOW,6)
            for toe in (-1,0,1):
                x = side*.108+toe*.03
                tip = z+.082-.009*abs(toe)
                patch((x,.025,tip),(.022,.026,.037),foot,SNOW,5)
                patch((x,.014,tip+.03),(.009,.01,.013),foot,SMOKE,3)
    tuft(0,.465,.392,0,-.169,-.068,.065,chest,SNOW)
    # Brush. Three successive pivots under a dark dorsal stripe.
    loft([(0,y,z,w,d,b,c) for y,z,w,d,b,c in [
        (.58,-.319,.046,.065,"tail",dark),(.546,-.399,.064,.085,"tail",dark),
        (.472,-.49,.078,.098,("tail","tail_tip",.45),mantle),
        (.39,-.55,.103,.128,"tail_tip",mantle),(.307,-.59,.102,.122,("tail_tip","tail_end",.6),coat),
        (.234,-.636,.081,.094,"tail_end",light),(.182,-.682,.048,.067,"tail_end",SNOW),
        (.147,-.736,0,0,"tail_end",light)]],12,True,pointed=True,buried=True)
    for name, length in CLIPS.items():
        rate = 60 if name in GAITS else 30
        skin.animation(name, [rig.pose(name,k/rate) for k in range(length*rate//30+1)], rate)
    kind = "wolf_grey" if grey else "wolf"
    skin.save(ROOT/"art"/"creatures"/kind/(kind+".glb"))


if __name__ == "__main__":
    build()
    build(True)
