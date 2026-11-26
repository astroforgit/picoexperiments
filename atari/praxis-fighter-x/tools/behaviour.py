"""Translate the cartridge's encounter programs into resumable 6502 routines."""
import math
from pathlib import Path


def number(value):
    s = str(value or 0)
    if '0x' in s:
        head, _, tail = s.lstrip('-')[2:].partition('.')
        return (-1 if s.startswith('-') else 1)*(int(head or '0',16)+int(tail or '0',16)/16**len(tail))
    return float(s)


def seq(d):
    return [v for k,v in d.items() if isinstance(k,int)]


def compile_behaviour(defs, entries, destination):
    lines = []
    def emit(*args):
        lines.extend(args)
    def table(key, data):
        data = list(data)
        emit(key)
        for i in range(0,len(data),24):
            emit(' dta '+','.join(str(x) for x in data[i:i+24]))
    def ref(v):
        return defs[v[1:]] if isinstance(v,str) and v.startswith('$') else v
    parts = ['tm','tu','tx','tv','t2','te','to','tt','pod','ts','podbul']
    configs = []
    def config(t,p,extra=None):
        if t <= 12:
            obj = dict(ref(defs['l0'][t]), **defs['ln'][p])
        else:
            obj = dict(defs[parts[t-13]])
            if 17 <= t <= 20:
                obj.update(defs['tb'])
        obj.update(extra or {})
        if (t,p,obj) not in configs:
            configs.append((t,p,obj))
        return configs.index((t,p,obj))
    ids=[config(int(e[5]),int(e[6]),e.get(7)) for e in entries]
    escort_cfg=config(22,0,defs['tw'])
    orbital_cfg=config(23,0)
    emit('escort_cfg = '+str(escort_cfg),'orbital_cfg = '+str(orbital_cfg))
    children={}
    for i,(t,p,obj) in enumerate(configs):
        children[i]=[]
        for part in seq(obj.get('tM',{})):
            key=part[1][1:]
            child=config(13+parts.index(key),0,part.get(2))
            children[i].append((child,int(part[2].get('x',0)),int(part[2].get('y',0))))
    # Bit 7 identifies the first spawn in an editor wave. Include boss parts
    # so that the runtime can keep the whole encounter together on a continue.
    assert len(configs)<128
    table('event_cfg',[cfg | (128 if i==0 or cfg!=ids[i-1] or int(e[1])>26
                             or int(e[5]) in (9,11,12) else 0)
                       for i,(cfg,e) in enumerate(zip(ids,entries))])
    for k,j in [('entry_dx',3),('entry_dy',4)]:
        table(k,[int(e[j])&255 for e in entries])
        table(k+'_hi',[255 if int(e[j])<0 else 0 for e in entries])
    fields=set()
    def field(k):
        fields.add(k)
        return 'var_'+k
    def lda(v): emit(' lda #'+str(v&255))
    def st(k,v):
        lda(v);emit(' sta '+field(k)+',x')
    def fixed(k,v):
        if k in ('ec','shotb','ai','an'): return round(number(v)*256)
        if k in ('oY','p','h','speed'):return round(number(v)*16)
        if k=='n9':return round(number(v)*1024)
        if k=='eG':return round(number(v)*256)
        if k in ('e3','eL'):return {'tspawn':1,'tcur':2,'tship':3,'tlegs':4}.get(v,0)
        return round(number(v))
    def reg(k):
        return {'x':'enx','y':'eny','h':'actor_vx','p':'actor_vy','M':'ehp'}.get(k) or field(k)
    def loadreg(k):
        if k in ('tg','tn','t1','ag','aw'):
            emit(' lda global_'+k)
        elif k=='null':lda(0)
        else:emit(' lda '+reg(k)+',x')
    def assign(k,v):
        lda(fixed(k,v));emit(' sta '+reg(k)+',x')
        if k in ('et','nh'):
            lda(fixed(k,v)>>8); emit(' sta '+field(k+'hi')+',x')
    def random_value(k,base,spread):
        if isinstance(spread,dict):
            emit(' jsr random_byte',' and #1',' tay')
            vs=seq(spread)
            emit(' lda '+intern('random',tuple(fixed(k,v)&255 for v in vs))+',y')
        else:
            width=fixed(k,spread)
            emit(' jsr random_byte')
            if width!=256:
                emit(' sta multiply_value');lda(width);emit(' jsr multiply_high')
        n=fixed(k,base)
        if n:emit(' clc',' adc #'+str(n&255))
        emit(' sta '+reg(k)+',x')
        if k in ('et','nh'):
            emit(' tay',' lda step_sign,y',' sta '+field(k+'hi')+',x')
    const={}
    def intern(name,values):
        key=(name,values)
        if key not in const:const[key]=name+'_'+str(len(const))
        return const[key]
    cfg_tables={}
    def column(name,fn):table(name,[fn(i,t,p,o) for i,(t,p,o) in enumerate(configs)])
    column('actor_kind',lambda i,t,p,o:t)
    for name,key,default in [('cfg_vx','h',0),('cfg_vy','p',0),('cfg_ax','n9',0),
                              ('cfg_angle','ec',0),('cfg_offset','an',0),('cfg_tx','et',0),
                              ('cfg_ty','nh',0),('cfg_growth','eG',0),('cfg_refx','e3',0),
                              ('cfg_refy','eL',0),('cfg_alt','alt',0)]:
        column(name,lambda i,t,p,o:(round(number(o.get(key,0))*number(o.get('e5',1))*1024) if key=='n9' else fixed(key,o.get(key,default)))&255)
    column('cfg_et_hi',lambda i,t,p,o:(fixed('et',o.get('et',0))>>8)&255)
    column('cfg_nh_hi',lambda i,t,p,o:(fixed('nh',o.get('nh',0))>>8)&255)
    column('cfg_push',lambda i,t,p,o:round(number(o.get('n0',0))*256))
    column('cfg_burn',lambda i,t,p,o:int(number(o.get('oL',0))))
    column('cfg_ground',lambda i,t,p,o:int(o.get('z')=='$nq'))
    column('cfg_hp',lambda i,t,p,o:int(number(o.get('M',1)))&255)
    column('cfg_hp_hi',lambda i,t,p,o:int(number(o.get('M',1)))>>8)
    column('cfg_radiusx',lambda i,t,p,o:max(1,round(number(o.get('om',2))/2)))
    column('cfg_radiusy',lambda i,t,p,o:max(1,round(number(o.get('ou',2))/2)))
    column('cfg_damageable',lambda i,t,p,o:int('M' in o))
    column('cfg_protected',lambda i,t,p,o:int('nv' in o or ('M' not in o and t not in (12,))))
    column('cfg_pair',lambda i,t,p,o:int('tq' in o))
    column('cfg_contact',lambda i,t,p,o:int(o.get('R') in ('$nG','$nH','$nJ','$nU') and 'lQ' not in o and 'er' in o))
    column('cfg_near',lambda i,t,p,o:int('ad' in o))
    column('cfg_exit',lambda i,t,p,o:int(number(o.get('exitx',0)))&255)
    column('cfg_legwait',lambda i,t,p,o:int(number(o.get('av',0)))&255)
    column('cfg_has_target',lambda i,t,p,o:int('et' in o))
    column('cfg_brake',lambda i,t,p,o:round(number(o.get('eN',0))*4))
    column('cfg_drag',lambda i,t,p,o:round((1-number(o.get('e5',1)))*2048))
    column('cfg_drift',lambda i,t,p,o:round(number(o.get('ee',0))*16))
    column('cfg_accelx',lambda i,t,p,o:round(number(o.get('lC',0))*1024))
    column('cfg_gate',lambda i,t,p,o:int(number(o.get('P',0)))>=99 and 1 or 0)
    for axis,key in [('x','er'),('y','o9')]:
        column('cfg_hitoff'+axis,lambda i,t,p,o:round(number(o.get(key,0))))
    def program_key(obj):
        ops=seq(ref(obj.get('eF',{})))
        uses_guns=any(op[1] in ('eU','a0') for op in ops)
        uses_children=any('oJ' in op for op in ops)
        return (str(ops),str(obj.get('nb')) if uses_guns else '',str(obj.get('tM')) if uses_children else '')
    scripts={}
    gun_commands={}
    for i,(t,p,obj) in enumerate(configs):
        # Specialize mount offsets and optional child-object commands at build time.
        script=ref(obj.get('eF',{}))
        signature=program_key(obj)
        if signature in scripts:continue
        name='script_'+str(i)
        scripts[signature]=name
        ops=seq(script)
        for j,op in enumerate(ops,1):
            emit(name+'_'+str(j))
            if t==11 and j==92:emit('walker_final_phase')
            a=seq(op);cmd=a[0];arg=a[1:]
            child=op.get('oJ')
            if child:
                emit(' stx script_owner',' lda child'+str(child)+',x',' cmp #255',
                     ' jeq '+name+'_'+str(j+1),' tax')
            if cmd=='a1':
                duration=max(0,number(arg[0])-(number(arg[1]) if len(arg)>1 else 0))
                ticks=max(0,math.ceil(duration)-1)
                if len(arg)>1:
                    waits=tuple(max(0,math.ceil(number(arg[0])-number(arg[1])*rank/10)-1)&255 for rank in range(82))
                    emit(' ldy rank_value',' lda '+intern('waits',waits)+',y')
                else:lda(ticks&255)
                emit(' sta wait_lo,x')
                lda(ticks>>8);emit(' sta wait_hi,x')
                n=name+'_'+str(j+1)
                emit(' lda #<'+n,' sta pc_lo,x',' lda #>'+n,' sta pc_hi,x',' rts')
            elif cmd=='a0' or cmd=='eU':
                command_start=len(lines)
                mount_obj=obj
                if child:mount_obj=ref(obj['tM'][int(child)][1])
                mounts=mount_obj.get('nb',{})
                mount_ids=seq(arg[0])
                for mk in mount_ids:
                    cycle=mk=='-1'
                    keys=list(mounts)
                    key=int(mk) if mk.lstrip('-').isdigit() else mk
                    mount=mounts.get(key,{1:0,2:0})
                    if cycle:
                        n=len([k for k in keys if isinstance(k,int)])
                        emit(' lda '+field('eV')+',x',' tay')
                        for akey,jj in [('muzzle_dx',1),('muzzle_dy',2)]:
                            arr=tuple(int(number(mounts[k][jj]))&255 for k in range(1,n+1))
                            emit(' lda '+intern('mount',arr)+',y',' sta '+akey)
                        emit(' iny',' cpy #'+str(n),' bcc *+4',' ldy #0',' tya',' sta '+field('eV')+',x')
                        ai=0
                    else:
                        for akey,jj in [('muzzle_dx',1),('muzzle_dy',2)]:
                            lda(int(number(mount[jj])));emit(' sta '+akey)
                        ai=keys.index(key) if key in keys else 0
                    if cmd=='a0':
                        lda(round(number(arg[1])*256));emit(' sta aim_bias')
                        lda(min(128,round(number(arg[2])*256)));emit(' sta aim_rate')
                        emit(' lda gun_set'+str(ai)+',x',' beq *+8',' lda gun_angle'+str(ai)+',x',' jmp *+6',' lda var_ec,x',' sta aim_current')
                        emit(' jsr aim_mount',' sta gun_angle'+str(ai)+',x',
                             ' lda #1',' sta gun_set'+str(ai)+',x')
                    elif arg[1] not in ('0','$chrgspark'):
                        speed=round(number(arg[2])*16)&255
                        lda(speed)
                        if speed<128:emit(' cmp '+field('oY')+',x',' bcs *+5',' lda '+field('oY')+',x')
                        emit(' sta shot_speed')
                        kind={'$msl':1,'$podbul':2,'$ts':3,'$th':4,'$tp':5,'$t9':6,'$lY':7,'$lZ':8,'$t7':9}.get(arg[1],0)
                        lda(kind);emit(' sta shot_kind')
                        emit(' lda gun_set'+str(ai)+',x',' beq *+8',' lda gun_angle'+str(ai)+',x',' jmp *+6',' lda '+field('ec')+',x',' sta base_angle')
                        spread=number(arg[4]);steps=int(arg[3]) if spread else 0
                        for m in range(steps+1):
                            angle=round(256*(-spread+2*spread*m/max(1,steps)))
                            jitter=round(number(arg[5])*256)
                            lda(jitter);emit(' jsr jitter_angle',' clc',' adc #'+str(angle&255),' clc',' adc base_angle',' jsr spawn_round')
                block=tuple(lines[command_start:])
                del lines[command_start:]
                if block:
                    label=gun_commands.setdefault(block,'gun_command_'+str(len(gun_commands)))
                    emit(' jsr '+label)
            elif cmd=='a2':
                if arg[0]=='eV':assign('eV',number(arg[1])-1)
                else:assign(arg[0],arg[1])
                if len(arg)>2 and arg[0] in ('tc','et'):
                    emit(' lda rank_value',' cmp #41',' bcc '+name+'_base'+str(j))
                    assign(arg[0],number(arg[1])+number(arg[2]))
                    emit(name+'_base'+str(j))
                if arg[0]=='et':st('target',1)
                if arg[0]=='x':
                    emit(' lda #0',' sta pos_xhi,x')
            elif cmd=='a5':
                random_value(*arg[:3])
                if arg[0]=='x':
                    emit(' lda #0',' sta pos_xhi,x')
            elif cmd=='ao':
                dest='local_y' if child and arg[0]=='y' else reg(arg[0])
                emit(' lda '+dest+',x',' clc',' adc #'+str(fixed(arg[0],arg[1])&255),' sta '+dest+',x')
            elif cmd=='ae':
                loadreg(arg[1]);emit(' sta '+reg(arg[0])+',x')
                if arg[0] in ('et','nh'):
                    if arg[1] in ('x','y'):emit(' lda pos_'+arg[1]+'hi,x')
                    else:emit(' tay',' lda step_sign,y')
                    emit(' sta '+field(arg[0]+'hi')+',x')
            elif cmd=='a3':
                emit(' lda '+reg(arg[0])+',x',' eor #255',' clc',' adc #1',' sta '+reg(arg[0])+',x')
                if arg[0] in ('et','nh'):
                    emit(' lda '+field(arg[0]+'hi')+',x',' eor #255',' adc #0',' sta '+field(arg[0]+'hi')+',x')
            elif cmd=='al':
                target=name+'_'+str(arg[0])
                if len(arg)==1:emit(' jmp '+target)
                else:
                    k=arg[1]
                    if len(arg)<4:
                        emit(' lda '+reg(k)+',x',' beq '+name+'_'+str(j+1),' dec '+reg(k)+',x')
                    v=int(number(arg[2])) if len(arg)>2 else 0
                    if k=='M':
                        emit(' lda hp_high,x',' cmp #'+str(v>>8),' jcc '+name+'_'+str(j+1),' jne '+target)
                    loadreg(k)
                    emit(' cmp #'+str((v&255)), ' jeq '+name+'_'+str(j+1),' jcs '+target)
            elif cmd=='aa':
                choices=seq(arg[0])
                emit(' jsr random_byte',' bmi '+name+'_choice'+str(j),' jmp '+name+'_'+str(choices[0]),
                     name+'_choice'+str(j),' jmp '+name+'_'+str(choices[1]))
            elif cmd=='ah':emit(' jsr walker_step_target')
            elif cmd=='a7' and arg[0]=='y':pass
            elif cmd not in ('oV','a7','ab','aj'):raise ValueError((name,op))
            if child:emit(' ldx script_owner')
        emit(name+'_'+str(len(ops)+1),' lda #0',' sta pc_hi,x',' rts')
    for code,label in gun_commands.items():emit(label,*code,' rts')
    def entry(i,t,p,o):
        sig=program_key(o)
        return scripts[sig]+'_1'
    for name,op in [('cfg_pcl','<'),('cfg_pch','>')]:
        column(name,lambda i,t,p,o:op+entry(i,t,p,o))
    for i in range(4):
        for axis,j in [('cfg_child',0),('cfg_cx',1),('cfg_cy',2)]:
            column(axis+str(i+1),lambda c,t,p,o:(children[c][i][j]&255) if i<len(children[c]) else (255 if j==0 else 0))
    for (name,values),label in const.items():table(label,values)
    for k in sorted(fields|set('ec oY et nh n9 e3 eL eG alt target ot tn tg eV an ai exitx nv av t_'.split())):
        emit('var_'+k+' :NEN dta 0')
    for j in range(11):
        emit('gun_angle'+str(j)+' :NEN dta 0','gun_set'+str(j)+' :NEN dta 0')
    table('angles_quadrant',[round(math.atan2(y,x)*128/math.pi) for y in range(16) for x in range(16)])
    table('unit_vector',[round(math.cos(i*math.pi/128)*127)&255 for i in range(256)])
    for label,fn in [('step_int',lambda x:x//16),('step_frac',lambda x:x%16),('step_sign',lambda x:-int(x<0))]:
        table(label,[fn((i+128)%256-128)&255 for i in range(256)])
    brake_tables = {}
    for _,_,obj in configs:
        divisor = number(obj.get('eN',0))*number(obj.get('n9',0))
        brake_tables.setdefault(divisor, 'braking_'+str(len(brake_tables)))
    for divisor,label in brake_tables.items():
        table(label,[min(255,math.ceil((v/16)**2/divisor)) if divisor else 0 for v in range(129)])
    for label,operator in [('brake_lo','<'),('brake_hi','>')]:
        column(label,lambda i,t,p,o:operator+brake_tables[number(o.get('eN',0))*number(o.get('n9',0))])
    emit('clear_program_vars')
    for k in sorted(fields):emit(' sta var_'+k+',x')
    for j in range(11):emit(' sta gun_set'+str(j)+',x')
    emit(' rts')
    destination.write_text('\n'.join(lines)+'\n')
    return [(t,p) for t,p,_ in configs]

