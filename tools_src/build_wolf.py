"""Generate both original wolves with python tools_src/build_wolf.py (NumPy and Pillow).
All dimensions in metres. Run Godot import and bake_creature_arts after a rig change.
"""
from pathlib import Path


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
    dark, coat, light = ((.09, .13, .21), (.36, .44, .57), (.74, .84, .95)) if grey else (
        (.13, .115, .14), (.47, .44, .46), (.85, .82, .8))

    def mantle(u, v):
        return dark if v > .67 else coat if v > -.25 else light if v > -.65 else SNOW

    def bib(u, v):
        return SNOW if v > .33 else light if v > -.25 else coat if v > -.6 else dark

    def patch(center, radii, bone, tint, n=8, slope=0):
        x, y, z = center
        a, b, c = radii
        loft([(x, y+b*t, z+b*t*slope, a*r, c*r, bone, tint)
              for t, r in [(1, .3), (0, 1), (-1, .32)]], n, True)

    hips, chest, neck, head = "hips", "chest", "neck", "head"
    # Haunch, short loin, barrel and keel.
    loft([(0, y, z, w, h, bone, mantle) for z, y, w, h, bone in [
        (-.386,.51,.052,.07,hips),(-.34,.506,.112,.12,hips),(-.26,.51,.135,.14,hips),
        (-.16,.514,.12,.135,(hips,"spine",.45)),(-.08,.51,.109,.129,"spine"),
        (.01,.49,.123,.161,("spine",chest,.4)),(.112,.483,.15,.196,chest),
        (.21,.49,.156,.209,chest),(.29,.501,.132,.178,chest),(.37,.53,.065,.104,chest)]],12)
    loft([(0,y,z,w,d,b,bib) for y,z,w,d,b in [
        (.745,.355,.083,.082,head),(.702,.325,.133,.137,(neck,head,.45)),
        (.645,.289,.159,.166,neck),(.57,.264,.17,.18,(chest,neck,.55)),
        (.49,.25,.148,.17,chest),(.39,.266,.105,.114,chest),(.307,.265,.036,.04,chest)]],12,True)

    # Head: bridge recedes below the brow, black lip, articulated lower jaw.
    loft([(0,y,z,w,h,head,mantle) for z,y,w,h in [
        (.317,.677,.078,.091),(.38,.681,.131,.126),(.438,.681,.142,.127),
        (.492,.68,.126,.112),(.536,.669,.093,.085),(.558,.653,.072,.06),
        (.62,.645,.059,.046),(.657,.643,.049,.036)]],12)
    patch((0,.65,.657),(.053,.033,.034),head,INK,12,.3)
    patch((0,.602,.576),(.07,.011,.086),head,INK,12)
    loft([(0,y,z,w,h,"jaw",SNOW if z>.56 else light) for z,y,w,h in [
        (.44,.597,.087,.049),(.516,.583,.079,.038),(.59,.583,.057,.025),
        (.642,.585,.045,.018),(.659,.589,.025,.01)]],10)
    patch((0,.604,.567),(.055,.009,.074),"jaw",(.34,.067,.079))
    for side, suffix in [(1,".L"),(-1,".R")]:
        def tuft(x,y,z,dx,dy,dz,w,b,tint):
            loft([(side*(x+dx*t),y+dy*t,z+dz*t,w*r,w*r*.83,b,tint)
                  for t,r in [(0,.61),(.28,1),(1,.035)]],6,True)

        # Ears and recessed warm inner pinnae.
        for inset, color in [(False,dark),(True,(.51,.33,.32))]:
            loft([(side*x,y,z+(.029 if inset else 0),w*(.62 if inset else 1),
                   d*(.34 if inset else 1),head,color) for x,y,z,w,d in [
                (.078,.733,.404,.061,.044),(.088,.775,.402,.058,.042),
                (.104,.829,.394,.038,.027),(.117,.888 if inset else .914,.389,.004,.004)]],7,True)
        # Angled eye sockets, amber iris and catchlight on the front planes of the mask.
        for x,y,z,w,h,d,col in [
            (.086,.704,.523,.036,.019,.024,INK),(.091,.703,.538,.021,.012,.014,(1,.49,.047)),
            (.094,.704,.548,.009,.012,.007,INK),(.09,.71,.554,.004,.004,.003,SNOW),
            (.09,.729,.51,.037,.011,.019,coat)]:
            patch((x*side,y,z),(w,h,d),head,col,7,-.6)
        tuft(.047,.611,.61,0,-.035,.002,.009,head,SNOW)
        tuft(.121,.704,.445,.05,-.084,-.082,.044,head,coat)
        tuft(.109,.666,.471,.05,-.093,-.062,.043,head,SNOW)
        tuft(.084,.637,.449,.049,-.111,-.062,.051,head,light)
        for i in range(3):
            tuft(.119,.688-i*.06,.286,.062,-.124,-.13,.06,neck if i==0 else chest,
                 [dark,coat,light][i])
        tuft(.062,.525,.39,.016,-.153,-.028,.05,chest,SNOW)
        tuft(.075,.629,-.265,.049,-.139,-.132,.054,hips,coat)

        for front in (True,False):
            upper, lower, ankle, foot = rig.leg(front,suffix)
            body = chest if front else hips
            # Blend across a joint with the adjacent rings only, never across limbs.
            rings = [
                (.62,.193,.04,.052,body),(.563,.217,.071,.11,(body,upper,.55)),
                (.487,.198,.08,.104,upper),(.417,.152,.067,.086,upper),
                (.355,.115,.046,.054,(upper,lower,.5)),(.307,.146,.04,.046,lower),
                (.224,.19,.034,.037,lower),(.144,.231,.031,.032,(lower,ankle,.57)),
                (.098,.244,.029,.031,ankle),(.044,.26,.034,.036,ankle)] if front else [
                (.62,-.25,.037,.055,body),(.55,-.26,.062,.105,(body,upper,.5)),
                (.479,-.234,.078,.118,upper),(.386,-.163,.077,.103,upper),
                (.343,-.13,.058,.065,(upper,lower,.5)),(.305,-.177,.049,.069,lower),
                (.253,-.265,.036,.058,lower),(.203,-.335,.033,.04,(lower,ankle,.52)),
                (.136,-.319,.025,.028,ankle),(.045,-.296,.032,.033,ankle)]
            loft([(side*.108,y,z,w,d,b,coat if y>.42 else light if y>.25 else SNOW)
                  for y,z,w,d,b in rings],8,True)
            z = rig.rest[foot][2]
            patch((side*.108,.039,z+.021),(.044,.036,.065),foot,light)
            for toe in (-1,0,1):
                x = side*.108+toe*.026
                tip = z+.082-.009*abs(toe)
                patch((x,.025,tip),(.018,.025,.036),foot,SNOW,6)
                patch((x,.014,tip+.03),(.009,.011,.015),foot,SMOKE,4)
    tuft(0,.465,.392,0,-.189,-.068,.065,chest,SNOW)
    # Brush. Three successive pivots under a dark dorsal stripe.
    loft([(0,y,z,w,d,b,c) for y,z,w,d,b,c in [
        (.58,-.319,.046,.065,"tail",dark),(.546,-.399,.064,.085,"tail",dark),
        (.472,-.49,.078,.098,("tail","tail_tip",.45),mantle),
        (.39,-.55,.091,.102,"tail_tip",mantle),(.307,-.59,.086,.087,("tail_tip","tail_end",.6),coat),
        (.23,-.61,.066,.071,"tail_end",light),(.168,-.639,.038,.046,"tail_end",SNOW),
        (.127,-.681,.004,.005,"tail_end",SNOW)]],12,True)
    for name, length in CLIPS.items():
        rate = 60 if name in GAITS else 30
        skin.animation(name, [rig.pose(name,k/rate) for k in range(length*rate//30+1)], rate)
    kind = "wolf_grey" if grey else "wolf"
    skin.save(ROOT/"art"/"creatures"/kind/(kind+".glb"))


if __name__ == "__main__":
    build()
    build(True)
