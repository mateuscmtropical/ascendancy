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
            if not run:
                turn("neck", -2+2*bounce+3*flex)
            turn("tail",(23 if run else 0)+(5 if run else 3)*sin(tau*cycle),8*sin(tau*(cycle-.12)))
            for i,landing in enumerate(touch):
                frame = (cycle*duration-landing)%duration
                # Linear during stance. Cubic recovery starts and ends at ground velocity.
                f = max(0,(frame-support)/(duration-support))
                along = speed*(support/2-frame+duration*smooth(f))/30
                lift = sin(f*tau/2)**1.35
                feet[i] = (along,clearance*lift, (52 if i%2 else 29)*lift*(1-f))
        elif clip=="Idle":
            # After three breathing cycles a standing wolf raises its muzzle to call.
            breath, scan = sin(tau*t/2),sin(tau*t/4)
            call = smooth((t-12)/.69)*smooth((14.6-t)/.66)
            if t>=12:
                breath = scan = 0
            turn("neck",3*breath-31*call,6*scan)
            turn("head",-2*breath-29*call,11*scan,3*scan)
            turn("jaw",1+breath+call*(21+3*sin(tau*t*4)))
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
            coil = pulse(t,0,.24,.4)
            snap = pulse(t,.25,.407,.83)
            shake = pulse(t,.4,.49,.59)-pulse(t,.52,.62,.8)
            move(-.113*coil-.048*snap,-.086*coil+.145*snap)
            turn("neck",18*coil+18*snap,16*shake)
            turn("head",-13*coil-8*snap,10*shake,18*shake)
            turn("jaw",34*pulse(t,.09,.303,.4)+5*pulse(t,.57,.7,.87))
            turn("tail",20*snap-7*coil)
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
            move(-.046*settle-.014*recoil,-.079*recoil)
            turn("neck",-22*recoil+9*settle,-21*recoil)
            turn("head",-13*recoil,7*settle,19*recoil)
            turn("jaw",19*recoil)
            turn("tail",16*settle)
        else:
            direction, impact = {"Death":(1,.63),"Death_B":(-1,.77),"Death_C":(1,.48)}[clip]
            drop = smooth((t-.08)/(.72*impact))
            roll = smooth((t-impact*.47)/(.53*impact))
            shock = pulse(t,0,.12,.32)
            settle = pulse(t,impact,impact+.08,impact+.31)
            move(-.21*drop-.133*roll+.016*settle,-.07*shock)
            turn("neck",-18*shock+24*drop)
            turn("head",11*drop,-direction*6*roll,12*settle)
            turn("jaw",18*shock+6*drop)
            turn("tail",12*drop,8*direction*roll)
            turn("tail_tip",10*settle)
            feet = [((.13 if i%2 else -.06)*drop,.03*drop,12*drop) for i in range(4)]
        if clip!="Idle":
            for i, contact in enumerate(feet):
                self.solve(pose,i,*contact,braced=clip=="Attack" and i%2==0)
        if clip.startswith("Death"):
            turn("hips",0,0,direction*(90*roll-4*settle))
        return {b:(loc,quat(*rot)) for b,(loc,rot) in pose.items()}
