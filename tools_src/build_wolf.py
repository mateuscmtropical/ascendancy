"""Generate both original wolves with python tools_src/build_wolf.py (NumPy and Pillow).
All dimensions in metres. Run Godot import and bake_creature_arts after a rig change.
"""
from pathlib import Path

import numpy as np

from wolf_motion import Rig, CLIPS, GAITS
from wolf_skin import Skin

ROOT = Path(__file__).resolve().parents[1]
INK = (.018, .016, .023)
SNOW = (.99, .97, .93)
SMOKE = (.19, .21, .25)


def build(grey=False):
    rig = Rig()
    skin = Skin(rig)
    sweep = skin.sweep
    oval = skin.oval
    dark, coat, light = ((.034, .055, .104), (.21, .31, .43), (.65, .79, .88)) if grey else (
        (.048, .043, .062), (.36, .275, .25), (.85, .74, .61))

    russet = (.36, .52, .68) if grey else (.51, .29, .18)
    eyes = (.1, .75, 1.) if grey else (1., .53, .033)

    def blend(a, b, value):
        t = max(0, min(1, value))
        return np.array(a)*(1-t)+np.array(b)*t

    def mask(u, v):
        temple = blend(russet, dark, (v+.04)*3.8)
        return blend(temple, light, (-v-.14)*2.3)

    def muzzle(u, v):
        return blend(SNOW, coat, max(0,v)**3*.8)

    def mantle(u, v):
        saddle = blend(coat, dark, (v-.06)*1.65)
        return blend(saddle, light, (-v-.2)*1.5)

    def bib(u, v):
        return blend(mantle(u, -v), SNOW, (v-.1)*1.2)

    hips, chest, neck, head = "hips", "chest", "neck", "head"
    # Haunch, short loin, barrel and keel.
    sweep([(0, y, z, w, h, bone, mantle) for z, y, w, h, bone in [
        (-.409,.518,.023,.038,hips),(-.378,.515,.089,.105,hips),(-.34,.508,.126,.142,hips),(-.26,.51,.148,.154,hips),
        (-.16,.514,.132,.137,(hips,"spine",.45)),(-.08,.514,.117,.126,"spine"),
        (.01,.496,.137,.164,("spine",chest,.4)),(.112,.494,.16,.215,chest),
        (.21,.504,.169,.223,chest),(.29,.501,.132,.178,chest),(.37,.53,.065,.104,chest)]],20)
    sweep([(0,y,z,w,d,b,bib) for y,z,w,d,b in [
        (.756,.355,.08,.083,head),(.717,.307,.146,.164,(neck,head,.45)),
        (.659,.262,.181,.202,neck),(.58,.25,.184,.204,(chest,neck,.55)),
        (.49,.254,.157,.178,chest),(.396,.265,.121,.142,chest),(.325,.259,.068,.098,chest),(.297,.258,.024,.035,chest)]],20,True)

    # Broad zygomatic arches lead into the stop, then a convex muzzle.
    sweep([(0,y,z,w,h,head,mask if z<.55 else muzzle) for z,y,w,h in [
        (.292,.673,.067,.076),(.344,.684,.126,.116),(.411,.685,.153,.131),
        (.464,.684,.152,.125),(.499,.679,.134,.113),(.53,.667,.108,.094),
        (.552,.654,.089,.071),(.585,.646,.081,.057),(.631,.645,.072,.048),
        (.66,.643,.061,.041),(.68,.645,.035,.029)]],24)
    # The nose rolls over the lip. Dark nostrils sit on its two lobes.
    sweep([(0,y,z,w,h,head,INK) for y,z,w,h in [
        (.655,.647,.038,.022),(.66,.668,.05,.034),
        (.658,.686,.049,.031),(.652,.699,.032,.022),(.65,.703,.009,.009)]],14)
    oval((0,.602,.586),(.074,.013,.091),head,INK,14,5)
    sweep([(0,y,z,w,h,"jaw",SNOW if z>.56 else light) for z,y,w,h in [
        (.429,.609,.083,.055),(.485,.597,.088,.051),(.538,.589,.074,.038),
        (.605,.585,.064,.026),(.648,.586,.054,.022),(.669,.589,.039,.017),
        (.68,.59,.016,.009)]],16)
    oval((0,.605,.57),(.057,.008,.075),"jaw",(.38,.071,.076),10,4)

    for side, suffix in [(1,".L"),(-1,".R")]:
        def tuft(x,y,z,dx,dy,dz,w,b,tint,arc=.045):
            skin.lock((side*x,y,z),(side*(x+dx),y+dy,z+dz),w,b,tint,
                      (side*arc,arc*.7,-arc*.5))

        oval((side*.029,.66,.695),(.012,.007,.006),head,(.004,.003,.005),8,4)
        # Rounded rim and a recessed, shaded ear lining, both on the head.
        sweep([(side*x,y,z,w,d,head,dark) for x,y,z,w,d in [
            (.122,.912,.367,.006,.006),(.119,.896,.362,.023,.014),
            (.107,.848,.365,.047,.027),(.096,.795,.381,.067,.04),
            (.088,.752,.39,.065,.044),(.08,.721,.392,.047,.036)]],12,True)
        skin.loft([(side*x,y,z,w,d,head,col) for x,y,z,w,d,col in [
            (.118,.885,.379,.004,.003,coat),(.112,.859,.388,.017,.007,(.43,.23,.22)),
            (.104,.829,.401,.03,.009,(.38,.19,.18)),(.094,.794,.413,.041,.012,(.21,.092,.09)),
            (.09,.769,.419,.032,.011,dark),(.09,.758,.417,.012,.005,dark)]],10,True)

        # Almond-shaped lids. Wrap the iris around the facial plane, with a clear glint.
        for x,y,z,w,h,d,col in [
            (.082,.701,.528,.043,.019,.024,INK),(.081,.701,.548,.018,.013,.009,eyes),
            (.081,.701,.556,.007,.011,.004,INK),(.076,.706,.56,.004,.004,.003,SNOW),
            (.082,.725,.512,.039,.009,.022,russet)]:
            first = len(skin.points)
            oval((x*side,y,z),(w,h,d),head,col,12 if w>.01 else 8,6,-.25)
            for point in skin.points[first:]:
                outward = point[0]*side-x
                point[1] += .34*outward
                point[2] -= .81*outward+4.5*outward**2
        # Upper canines point into the closed mouth. Their tips curve backwards.
        for x,z,length in [(.056,.627,.042),(.064,.579,.024)]:
            skin.lock((side*x,.615,z),(side*x,.615-length,z-.006),
                      .012,head,SNOW,(0,0,.014),6)
        # Staggered cheek locks grow under the cheekbones, not on the outer surface.
        tuft(.096,.718,.443,.105,-.029,-.176,.055,head,blend(dark,coat,.62))
        tuft(.103,.68,.463,.113,-.057,-.152,.056,head,blend(coat,russet,.72))
        tuft(.092,.651,.486,.11,-.078,-.147,.056,head,light)
        tuft(.081,.623,.466,.084,-.107,-.103,.057,head,SNOW)

        # A high ruff flows down into the shoulder. Its roots travel with the neck.
        tuft(.032,.72,.336,.007,.092,-.24,.079,neck,dark,.114)
        tuft(.073,.692,.295,.058,.053,-.265,.089,neck,dark,.095)
        tuft(.065,.652,.232,.027,.049,-.314,.09,(neck,chest,.6),blend(dark,coat,.28),.1)
        for i in range(4):
            tuft(.106,.685-i*.05,.307,.095-i*.005,-.009-.061*i,-.256+.028*i,
                 .072,neck if i==0 else (neck,chest,.68) if i==1 else chest,
                 [dark,blend(dark,coat,.65),coat,blend(coat,russet,.7)][i],.105)
        tuft(.115,.602,.349,.068,-.162,-.057,.066,(neck,chest,.8),light)
        tuft(.084,.556,.378,.042,-.191,-.046,.064,chest,SNOW)
        tuft(.046,.508,.383,.026,-.197,-.066,.058,chest,light)
        tuft(.114,.545,-.242,.042,-.122,-.133,.056,("thigh"+suffix,hips,.38),coat)
        tuft(.085,.592,-.263,.04,-.106,-.15,.056,hips,coat)

        for front in (True,False):
            upper, lower, ankle, foot = rig.leg(front,suffix)
            body = chest if front else hips
            # Blend across a joint with the adjacent rings only, never across limbs.
            rings = [
                (.642,.193,.025,.046,body),(.563,.217,.082,.117,(body,upper,.55)),
                (.487,.198,.088,.112,upper),(.417,.152,.069,.093,upper),
                (.355,.115,.052,.061,(upper,lower,.5)),(.307,.146,.046,.05,lower),
                (.224,.19,.04,.041,lower),(.144,.231,.035,.037,(lower,ankle,.57)),
                (.098,.244,.037,.038,ankle),(.052,.26,.044,.045,ankle)] if front else [
                (.633,-.25,.021,.04,body),(.557,-.26,.067,.107,(body,upper,.5)),
                (.479,-.234,.094,.139,upper),(.386,-.163,.084,.111,upper),
                (.343,-.13,.062,.076,(upper,lower,.5)),(.305,-.177,.049,.069,lower),
                (.253,-.265,.036,.058,lower),(.203,-.335,.033,.04,(lower,ankle,.52)),
                (.136,-.319,.035,.037,ankle),(.052,-.296,.041,.042,ankle)]
            sweep([(side*(.069 if b==body else .108),y,z,w,d,b,
                   dark if y>.6 else coat if y>.34 else russet if y>.23 else light if y>.12 else SNOW)
                  for y,z,w,d,b in rings],14,True,buried=True)
            z = rig.rest[foot][2]
            # A carpal arch broadens into the pad. The two middle toes lead.
            skin.loft([(side*.108,y,z+offset,w,d,foot,tint) for y,offset,w,d,tint in [
                (.094,-.008,.023,.028,light),(.075,.001,.04,.044,SNOW),
                (.058,.014,.052,.059,SNOW),(.039,.021,.06,.07,SNOW),
                (.017,.024,.059,.066,light),(.004,.025,.048,.055,coat)]],14,True,buried=True)
            for toe in (-1.5,-.5,.5,1.5):
                x = side*.108+toe*.027
                tip = z+.08-.014*(abs(toe)-.5)
                oval((x,.027,tip),(.019,.028,.037),foot,SNOW,8,5,-.18)
                oval((x,.016,tip+.029),(.008,.01,.014),foot,SMOKE,6,4,-.52)
    skin.lock((0,.505,.393),(0,.271,.316),.074,chest,SNOW,(0,.018,.107))

    # Brush. Three successive pivots under a dark dorsal stripe.
    def brush(u, v):
        return mantle(u, -v)

    skin.loft([(0,y,z,w,d,b,c) for y,z,w,d,b,c in [
        (.58,-.319,.046,.065,"tail",dark),(.546,-.399,.069,.087,"tail",dark),
        (.508,-.451,.08,.102,("tail","tail_tip",.2),brush),
        (.472,-.49,.089,.113,("tail","tail_tip",.45),brush),
        (.43,-.526,.101,.125,"tail_tip",brush),(.39,-.55,.109,.134,"tail_tip",brush),(.347,-.573,.111,.135,("tail_tip","tail_end",.25),brush),
        (.307,-.59,.106,.125,("tail_tip","tail_end",.6),brush),
        (.269,-.613,.095,.11,"tail_end",coat),
        (.234,-.636,.081,.094,"tail_end",light),(.182,-.682,.048,.067,"tail_end",SNOW),
        (.16,-.721,.025,.034,"tail_end",light),(.149,-.763,0,0,"tail_end",light)]],18,True,pointed=True,buried=True)
    for name, length in CLIPS.items():
        rate = 60 if name in GAITS else 30
        skin.animation(name, [rig.pose(name,k/rate) for k in range(length*rate//30+1)], rate)
    kind = "wolf_grey" if grey else "wolf"
    skin.save(ROOT/"art"/"creatures"/kind/(kind+".glb"))


if __name__ == "__main__":
    build()
    build(True)
