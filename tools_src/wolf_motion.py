"""Bake canine motion in place at 30 Hz (60 Hz for support accuracy). Solve the wrist/hock first, then the elbow/stifle."""
from math import atan2, acos, sin, cos, tau, radians, degrees

import numpy as np

CLIPS = dict(Idle=438, Walk=16, Trot=12, Run=10, Howl=78, Attack=27, Hit=12,
             Death=36, Death_B=40, Death_C=32)
# Speed, support frames, touchdown frames in order LH LF RH RF, clearance
GAITS = dict(Walk=(1.4, 10, [0,4,8,12], .071), Trot=(3.1, 5, [0,6,6,0], .103),
             Run=(7.5, 2, [0,6,1,5], .158))


def smooth(t):
    t = max(0, min(1, t))
    return t*t*(3-2*t)


def pulse(t, start, peak, end):
    return smooth((t-start)/(peak-start))*smooth((end-t)/(end-peak))


def quat(x=0, y=0, z=0):
    a,b,c = [radians(v)/2 for v in (x,y,z)]
    i,j,k = sin(a),sin(b),sin(c)
    l,m,n = cos(a),cos(b),cos(c)
    return [i*m*n+l*j*k,l*j*n-i*m*k,l*m*k-i*j*n,l*m*n+i*j*k]


def pitch(angle):
    c,s = cos(radians(angle)),sin(radians(angle))
    return np.array([[1,0,0],[0,c,-s],[0,s,c]])


class Rig:
    def __init__(self):
        self.names, self.rest, self.local, self.parent = [], {}, {}, {}

        def add(name, parent, y, z, x=0):
            self.names.append(name)
            self.parent[name] = parent
            self.rest[name] = np.array([x,y,z],float)
            self.local[name] = self.rest[name]-self.rest.get(parent,0)

        add("root",None,0,0)
        add("hips","root",.535,-.24)
        add("spine","hips",.524,-.074)
        add("chest","spine",.543,.125)
        add("neck","chest",.577,.261)
        add("head","neck",.666,.39)
        add("jaw","head",.603,.467)
        add("tail","hips",.55,-.346)
        add("tail_tip","tail",.467,-.49)
        add("tail_end","tail_tip",.31,-.588)
        self.legs = []
        for side in (".L",".R"):
            for front in (False,True):
                chain = self.leg(front,side)
                self.legs.append(chain)
                parent = "chest" if front else "hips"
                joints = [(.56,.222),(.355,.115),(.144,.231),(.045,.26)] if front else [
                    (.535,-.25),(.343,-.13),(.203,-.335),(.045,-.296)]
                for bone,(y,z) in zip(chain,joints):
                    add(bone,parent,y,z,.108 if side==".L" else -.108)
                    parent = bone

    @staticmethod
    def leg(front,side):
        stems = ("shoulder","forearm","pastern","forefoot") if front else ("thigh","shin","hock","hindfoot")
        return [stem+side for stem in stems]

    def solve(self, pose, index, along, up, fold, braced):
        upper, lower, ankle, paw = self.legs[index]
        parent = self.parent[upper]
        start = self.rest["hips"]+pose["hips"][0]-self.local["hips"]
        tilt = 0
        for bone in (["hips","spine","chest"] if index%2 else ["hips"]):
            if bone!="hips":
                start += pitch(tilt)@self.local[bone]
            tilt += pose[bone][1][0]
        start += pitch(tilt)@self.local[upper]
        goal = self.rest[paw]+[0,up,along]
        delta = goal-start

        def bearing(v):
            return degrees(atan2(-v[2],-v[1]))

        def length(b):
            return np.linalg.norm(self.local[b])

        # Metatarsals tilt forward of the rest of the leg, leaving the hock behind.
        distal = bearing(delta) - (4 if index%2 else 18) + fold*(.67 if index%2 else .08)
        target = delta-pitch(distal)@np.array([0,-length(paw),0])
        a,b = length(lower),length(ankle)
        # The planted rear legs brace for the snap. Keep the hock angle fixed
        # and solve from stifle to pad as a single lever for this short push.
        if braced:
            target = delta
            b = np.linalg.norm(self.local[ankle]+self.local[paw])
        d = np.linalg.norm(target)
        bend = degrees(acos(np.clip((a*a+d*d-b*b)/(2*a*d),-1,1)))
        first = bearing(target)+(bend if index%2 else -bend)
        second = bearing(target-pitch(first)@np.array([0,-a,0]))
        turns = [first-bearing(self.local[lower]), second-bearing(self.local[ankle]),
                 distal-bearing(self.local[paw]), fold]
        if braced:
            turns[1] = turns[2] = second-bearing(self.local[ankle]+self.local[paw])
        for bone,angle in zip(self.legs[index],turns):
            pose[bone][1][0] = angle-tilt
            tilt = angle

    def pose(self, clip, t):
        pose = {b:[self.local[b].copy(), [0.,0.,0.]] for b in self.names}

        def turn(bone, x, y=0, z=0):
            pose[bone][1] = [x,y,z]

        def move(y,z=0):
            pose["hips"][0] += [0,y,z]

        feet = [(0,0,0)]*4
        if clip in GAITS:
            speed, support, touch, clearance = GAITS[clip]
            duration = CLIPS[clip]
            cycle = t*30/duration
            run = clip=="Run"
            bounce = cos(2*tau*(cycle-(.15 if run else .22)))
            move(-(.045 if run else .047 if clip=="Trot" else .019)-(.031 if run else .013)*bounce)
            flex = sin(tau*(cycle-.13))
            turn("hips", (6 if run else 1.7)*flex)
            if run:
                turn("spine", -10*flex)
            # Counter the back's flex with the neck. The muzzle leads as the forepaws reach.
            if run:
                turn("neck", 9+4*flex-3*bounce, 2*sin(tau*cycle))
                turn("tail_tip", 9*sin(tau*(cycle-.23)), -6*flex)
            else:
                turn("neck", 2+2*bounce-1.7*flex, 3*flex)
                turn("head", -2-2*bounce, -2*flex, -2*flex)
                turn("tail_tip", 4*sin(tau*(cycle-.17)), 6*sin(tau*(cycle-.3)))
            turn("tail",(23 if run else 0)+(5 if run else 3)*sin(tau*cycle),8*sin(tau*(cycle-.12)))
            for i,landing in enumerate(touch):
                frame = (cycle*duration-landing)%duration
                # Linear during stance. Cubic recovery starts and ends at ground velocity.
                f = max(0,(frame-support)/(duration-support))
                along = speed*(support/2-frame+duration*smooth(f))/30
                # Flex on the way up, extend the toes before contact. Neither correction
                # displaces a planted foot, including the wrap to frame zero.
                lift = sin(f*tau/2)**1.35
                reach = (0.027 if run else .012)*lift*sin(tau*(f-.5))
                curl = (34 if i%2 else 21)*pulse(f,0,.32,.72)-9*pulse(f,.62,.81,1)
                feet[i] = (along+reach,clearance*lift*(1.12-.24*f),curl)
        elif clip=="Idle":
            # Watch, scent the air twice, then raise the muzzle for a call.
            breath, scan = sin(tau*t/2),sin(tau*t/4)
            call = smooth((t-12)/.69)*smooth((14.6-t)/.66)
            if t>=12:
                breath = scan = 0
            look = pulse(t,1.7,2.18,3.6)-pulse(t,6.1,6.44,8.65)
            scent = pulse(t,4.4,4.65,5.08)+pulse(t,4.87,5.14,5.58)
            listen = pulse(t,8.9,9.5,11.4)
            turn("neck",2.3*breath-31*call-7*scent+8*listen,5*scan+11*look)
            turn("head",-1.6*breath-29*call-5*scent-3*listen,7*scan+16*look,7*look-10*listen)
            turn("jaw",(2+1.6*breath)*(1-call)+call*(22+3*sin(tau*t*4)))
            for i,b in enumerate(("tail","tail_tip","tail_end")):
                phase = min(t,12)
                turn(b,3*sin(tau*phase/2-i*.4)+6*call,9*sin(tau*phase/4-i*.52))
        elif clip=="Howl":
            inhale = pulse(t,0,.38,.82)
            call = smooth((t-.38)/.51)*smooth((2.6-t)/.65)
            move(-.073*inhale-.013*call,-.032*inhale)
            turn("neck",17*inhale-32*call)
            turn("head",4*inhale-31*call,4*call)
            turn("jaw",call*(23+3*sin(tau*t*4)))
            turn("tail",9*call)
            turn("tail_tip",4*call,10*call)
        elif clip=="Attack":
            coil = pulse(t,0,.245,.388)
            snap = pulse(t,.255,.4,.815)
            shake = pulse(t,.4,.49,.59)-pulse(t,.52,.62,.8)
            brace = pulse(t,.37,.475,.65)
            move(-.132*coil-.044*snap-.039*brace,-.093*coil+.148*snap)
            turn("spine", 5*coil-6*snap+4*brace)
            turn("neck",12*coil+18*snap+6*brace,12*coil+16*shake)
            turn("head",-18*coil-7*snap,10*shake-6*coil,18*shake-13*coil)
            turn("jaw",39*pulse(t,.113,.317,.399)+5*pulse(t,.57,.7,.87))
            turn("tail",26*snap-5*coil, -19*coil+12*shake)
            turn("tail_end",23*pulse(t,.35,.56,.88),-12*shake)
            for i in (1,3):
                # Lead with the left paw. Hold each pad fixed between landing and push-off.
                phase = t if i==1 else t-.056
                step = smooth((phase-.25)/.15)*smooth((.78-phase)/.24)
                lift = .087*pulse(phase,.24,.33,.415)+.054*pulse(phase,.52,.64,.8)
                feet[i] = ((.174 if i==1 else .127)*step,lift,0)
        elif clip=="Hit":
            recoil = pulse(t,0,.086,.36)
            settle = pulse(t,.08,.19,.4)
            move(-.066*settle-.023*recoil,-.09*recoil)
            turn("spine", -7*recoil+5*settle)
            turn("tail_tip", -10*settle, -21*pulse(t,.11,.25,.4))
            feet[3] = (-.082*settle,.062*pulse(t,.035,.13,.24)+.033*pulse(t,.23,.3,.4),0)
            turn("neck",-17*recoil+12*settle,-24*recoil+6*settle)
            turn("head",-13*recoil,7*settle,19*recoil)
            turn("jaw",19*recoil)
            turn("tail",16*settle)
        else:
            direction, impact = {"Death":(1,.63),"Death_B":(-1,.77),"Death_C":(1,.48)}[clip]
            drop = smooth((t-.08)/(.72*impact))
            roll = smooth((t-impact*.47)/(.53*impact))
            shock = pulse(t,0,.12,.32)
            settle = pulse(t,impact,impact+.08,impact+.31)
            move(-.087*drop,-.07*shock)
            # Forequarters buckle first on C. On B the hind legs fold first.
            buckle = pulse(t,.07,impact*.52,impact)
            turn("spine", {"Death":6,"Death_B":-11,"Death_C":14}[clip]*buckle)
            turn("neck",-18*shock+24*drop+8*settle)
            turn("head",11*drop,-direction*6*roll,12*settle)
            turn("jaw",18*shock+6*drop)
            turn("tail",14*drop, direction*(8*roll-17*buckle))
            turn("tail_tip",10*settle+8*buckle)
            turn("tail_end", -16*pulse(t,impact,impact+.19,impact+.47))
            feet = []
            for i in range(4):
                top = (i<2)==(direction>0)
                fall = smooth((t-impact*(.32 if top else .22))/(.67*impact))
                extension = (.22 if i%2 else -.16) if top else (.095 if i%2 else -.022)
                feet.append((extension*fall,(.095 if top else .025)*fall,(30 if top else 8)*fall))
        if clip!="Idle":
            for i, contact in enumerate(feet):
                self.solve(pose,i,*contact,braced=clip=="Attack" and i%2==0)
        if clip.startswith("Death"):
            # Once the body rolls, lowering the pelvis moves the whole skeleton.
            # Solving for ground height again would fold the legs into the rib cage.
            pose["hips"][0][1] += -.248*roll+.015*settle
            turn("hips",0,0,direction*(90*roll-4*settle))
        return {b:(loc,quat(*rot)) for b,(loc,rot) in pose.items()}
