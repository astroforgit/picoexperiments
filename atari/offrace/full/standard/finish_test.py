"""From full: python3 standard/finish_test.py xe."""
exec(open('standard/preview-xl.py').read().split('run(12)\nmenu')[0])
assert xe
run(15)
press('dddfddf')
grades=(base/'build/grades').read_bytes()
curves=(base/'build/curve').read_bytes()
def put(name,data):
    r[L[name]:L[name]+len(data)]=data
for grade in range(13):
    profile=grades[106*grade:106*(grade+1)]
    put('HILLROWS',bytes(150+n for n in profile[:42]))
    put('BOTTOMS',profile[42:])
    for bend in (0,16,32):
        offsets=bytes(curves[bend*42+n] for n in profile[:42])
        put('CURVE',offsets)
        cases=[(260096+32*i,i) for i in range(-1,64)]
        cases.extend((32*i,40+i if i<24 else -1) for i in range(25))
        for distance,step in cases:
            start=0x4800 if step&1 else 0x4000
            poke('back',start>>8)
            put('DIST',distance.to_bytes(3,'little'))
            r[start-1:start+1681]=bytes([170])*1682
            a.call(L['RACELINES'])
            expected=bytearray([170])*1682
            if step>=0:
                y=profile[42+step]
                for line in (y,y+1):
                    offset=offsets[line]
                    center=128-4*(offset%64)-2*(offset//64)
                    radius=6+round(profile[line]*1.52)
                    for x in range(max(0,center-radius),min(160,center+radius+1)):
                        ink=3 if (x//(1 if y<16 else 2)+line-y)%2==0 else 0
                        i=1+40*line+x//4
                        expected[i]^=(2^ink)<<(6-2*(x%4))
            assert r[start-1:start+1681]==expected,(grade,bend,distance)
print('PASS: full start and finish lines and untouched shoulders across 13 profiles, 3 bends and 90 distances')
