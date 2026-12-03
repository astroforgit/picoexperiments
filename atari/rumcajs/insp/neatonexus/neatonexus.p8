pico-8 cartridge // http://www.pico-8.com
version 35
__lua__
-- captain neat-o time nexus
-- by paranoid cactus

-- enable big map
poke(0x5f56,0x80)
poke(0x5f57,0)
-- prevent button repeats
poke(0x5f5c,255)

function _init()
	framet,game,ending,clouds,gemtotal,pickupbounce,currentmusic,levels,tiledefs,secretcount=rnd(32767),{updategame,drawgame,newgame},{updateend,drawend,initend},{},0,0,24,{},{},0
	-- hp;sprsize;walksprs;dizzysprs;bumpsprs;shootsprs;bombsprs;bulletsprs;bulletsplashcol;isboss;bosshp;palt;bulletpal;turnonhit
	monsterdefs,nextstate=bigsplit("3;1,1;94,95$4;1,1;74,75$4;1,1;92,93;;;215,216;;78;13;;;;3,2,3,4,5,6,7,8,9,10,11,11$4;1,1;90,91;;;;;;;;;;;1$4;2,2;36,38,40,42;32,34,224;44,46$6;2,2;192,194,196,194;192;;196;;78,79;13;;;12;;1$50;2,2;231;;;227,229,227,231;;200,202,204,206;8;18,102$16;7,3;217;217;;217;217;155;10;1920,1992;30;12;;"),game
	for i=1,#psdata do
		add(plsprs,split(psdata[i]))
	end
	for i=1,#tiledata do
		bigsplit(tiledata[i],tiledefs)
	end
	readlevel(leveldata[1])
	local addr=8192
	for b in all(binlens) do
		readlevel(nil,addr,addr+b)
		addr+=b
	end
	-- for ld in all(leveldata) do
		-- readlevel(ld)
	-- end
end

function readlevel(ld,addr,length)
	local level,i={},addr or 1
	length=length or #ld
	while i<length do
		local block,val={}
		for j=0,4 do
			val=addr and peek(i) or tonum("0x"..sub(ld,i,i+1))
			if j!=0 then
				val=val==255 and -1 or val
			elseif val>=64 and val<=66 then
				secretcount+=1
			elseif val==74 then
				gemtotal+=1
			end
			add(block,val)
			i+=addr and 1 or 2
			if j==2 and block[1]>69 then
				break
			end
		end
		add(level,block)
	end
	add(levels,level)
end

function bigsplit(source,dest)
	local tbl1str,tbl1=split(source,"$",false),dest and add(dest,{}) or {}
	for i=1,#tbl1str do
		local tbl2str,tbl2=split(tbl1str[i],";",false),add(tbl1,{})
		for j=1,#tbl2str do
			if tbl2str[j]=="" then
				add(tbl2,false)
			else
				add(tbl2,split(tbl2str[j]))
			end
		end
	end
	return tbl1
end

function _update60()
	if nextstate then
		state,nextstate=nextstate
		if state[3] then
			state[3]()
		end
	end
	state[1]()
end

function _draw()
	cls(12)
	state[2]()
	pal(15,130,1)
end

-->8
-- states
function updategame()
	framet=(framet+1)%30000
	srand(framet)
	
	if not msg then
		pickupbounce=(pickupbounce+0.015)%1
		
		for p in all(platforms) do
			p:update()
		end
		if killplayert then
			killplayert-=1
			if killplayert<=0 then
				loadlevel()
			end
		else
			player:update()
		end
		for b in all(bombs) do
			b:update()
		end
		for m in all(monsters) do
			m:update()
		end
		for p in all(particles) do
			p:update()
		end
		--bullets
		for b in all(bullets) do
			b:update()
		end
	end
	paused=btn(6)
end

function drawgame()
	cls(bgcol)
	local ssx,ssy=0,0
	if scrshake then
		ssx,ssy=(rnd(2)-1)*scrshake/30,(rnd(2)-1)*scrshake/30
		scrshake=scrshake>0 and scrshake-1
	end
	camera(mid(player.renderx-64,levelx,levelw)+ssx,mid(player.y-72,levely,levelh)+ssy)
	
	paltblue()
	map(0,0,0,0,254,127)
	palt()
	
	-- platforms
	for p in all(platforms) do
		if abs(p.x-player.x)<190 or abs(p.y-player.y)<190 then
			pal(p.col)
			p:draw()
		end
	end
	pal()
	
	-- pickups
	local puy=sin(pickupbounce)
	for p in all(pickups) do
		if abs(p.x-player.x)<133 or abs(p.y-player.y)<133 then
			pal(allblacks)
			for i=1,7,2 do
				spr(p.s,p.x+i%3-1,p.y-1.5+puy+i\3)
			end
			pal(p.col)
			spr(p.s,p.x,p.y-0.5+puy)
			pal()
		end
	end
	
	-- monsters
	for m in all(monsters) do
		m:draw()
	end
	
	--bullets
	for b in all(bullets) do
		b:draw()
	end
	pal()
	
	-- particles
	for p in all(particles) do
		p:draw()
	end
	
	paltblue()
	-- secret walls
	for s in all(secrets) do
		if not (s.x>player.x+128 or s.x+s.w<player.x-128 or s.y>player.y+128 or s.y+s.h<player.y-134) then
			fillp(secrpfill[min(s.hide\3+1,5)]+0b0.11)
			drawblock(s.block,s.x,s.y)
			fillp()
		end
	end
	map(0,0,0,0,254,127,1)
	palt()
	
	-- draw player
	if killplayert then
		pal(12,13)
		-- player dying sprite
		killy+=killvy
		killvy+=(killvy>0.5 and 0.2 or 0.04)
		spr(12,player.x-7,killy-16,2,2,killplayert%16<8)
		pal()
	else
		-- normal player state
		player:draw()
	end

	for b in all(bombs) do
		b:draw()
	end

	-- switches
	for s in all(switches) do
		pal(s.col)
		spr(70+max(s.d,0),s.x,s.y)
		if s.locked then
			spr(73,s.x,s.y)
		end
		if s.hint then
			local showbtn=true
			if s.locked then
				rectfill(s.x,s.y-31,s.x+7,s.y-20,7)
				rectfill(s.x-1,s.y-30,s.x+8,s.y-21,7)
				rectfill(s.x,s.y-30,s.x+7,s.y-21,0)
				spr(72,s.x,s.y-29)
				showbtn=s.canopen
			end
			pal()
			if showbtn then
				ovalfill(s.x,s.y-18,s.x+8,s.y-12,1)
				print("⬆️",s.x+1,s.y-17,7)
			end
		end
	end
	pal()
	

	camera()
	rectfill(1,1,1+hpmax*9,8,0)
	for i=0,hpmax-1 do
		if player.hp<=i then
			pal(bluehearts)
		end
		spr(85,2+i*9,1)
	end
	pal()
	
	local kx=2
	for p in all(pickedup) do
		if p.key then
			rectfill(kx-1,10,kx+8,19,0)
			pal(p.col)
			spr(72,kx,11)
			kx+=11
			pal()
		end
	end
	if gun[1]>0 then
		rectfill(80,1,100,9,0)
		spr(87,82,2)
		print("❎",92,3,7)
	end
	if bomb[1]>0 then
		rectfill(58,1,78,9,0)
		spr(89,60,2)
		print("⬇️",70,3,7)
	end
	rectfill(102,1,126,9,0)
	spr(104,104,2,1,0.9)
	print(gems[1],126-#tostr(gems[1])*4,3,13)
	if boss then
		if boss.bosshp then
			rectfill(10,116,117,123,0)
			if recharge then
				rectfill(11,117,11+recharge*105,118,(recharge*20)\1%2==0 and 2 or 13)
			else
				rectfill(11,117,11+boss.bosshp/30*105,118,13)
			end
		end
		rectfill(10,119,117,123,0)
		rectfill(11,120,11+boss.hp/boss.maxhp*105,122,8)
	end
	if msg then
		msg[2]-=1
		local w=#msg[1]*2
		rectfill(58-w,44,70+w,56,2)
		rectfill(60-w,46,68+w,54,8)
		print(msg[1],64-w,48,7)
		if msg[2]<=0 then
			msg=nil
			music(currentmusic,0,3)
		end
	end
	if paused then
		rectfill(36,21,92,33,1)
		--spr(88,43,17)
		--print(pages[1],79+(pages[1]<10 and 4 or 0),19,7)
		local text="secrets "..secretsfound.."/"..secretcount
		print(text,65-#text*2,25,9)
		--print(gemtotal)
	end
end

function paltblue()
	palt(0,false)
	palt(12,true)
end

function initend()
	for i=1,20 do
		add(clouds,{x=-4+rnd(134),y=-4+rnd(128),vx=0.2+i/20,b=rnd(2)\1})
	end
end

function updateend()
	for c in all(clouds) do
		c.x-=c.vx
		if c.x<-32 then
			c.x,c.y=128,-4+rnd(128)
		end
	end
end

function drawend()
	paltblue()
	for c in all(clouds) do
		if c.b==0 then
			spr(140,c.x,c.y,4,1)
		else
			spr(157,c.x,c.y,3,1)
		end
	end	
	for i=1,7,2 do
		print("congratulations",33+i%3,61+i\3,2)
	end
	print("congratulations",34,62,10)
end

-->8
-- entities
function newplayer(x,y,f,hp)
	killplayert=nil
	local vx,vy,s,at,ct,jt,jb,ascend,plat,shoott,showgunt,bombt,hitflash=0,0,1,5,0,0,0,false,nil,0,0,0,0
	player={x=x,y=y,renderx=x,f=f,hp=hp,
		update=function(self)
			--squashdeath=false
			-- input
			if btn(0) then
				vx,f=max(vx-0.25,-1.35),true
			elseif btn(1) then
				vx,f=min(vx+0.25,1.35),false
			else
				-- not moving left or right so slow down
				local a=ct<4 and 0.0125 or 0.125
				vx-=vx~=0 and vx/abs(vx)*a or vx
				if abs(vx)<0.15 then
					vx=0
				end
			end
			
			-- switches
			for i=1,#switches do
				local s=switches[i]
				s.hint=false
				if self.x>s.x-8 and self.x<s.x+16 and self.y==s.y+8 then
					if s.locked and not s.canopen then
						for pu in all(pickedup) do
							if s.lock==pu.key then
								s.canopen,s.key=true,pu
								break
							end
						end
					end
					if btnp(2) then
						if s.canopen then
							del(pickedup,s.key)
							del(inv,s.key)
							s.locked=false
						end
						if not s.locked then
							s.d*=-1
							platforms[i]:activate(s.d)
							sfx(63)
						end
					end
					s.hint=true
				end
			end
			
			-- shoot
			shoott,showgunt=max(shoott-1,0),max(showgunt-1,0)
			if gun[1]>0 and shoott<=0 and btn(5) then
				local dir=f and -4 or 4
				newbullet(self.x+dir*2.25,self.y-6.5+vy,dir,{76,77},9,self)
				sfx(60)
				shoott,showgunt=15,30
			end
			-- drop bomb
			bombt=max(bombt-1,0)
			if bomb[1]>0 and bombt<=0 and btnp(3) then
				newbomb(self.x,self.y-4,self)
				bombt=30
			end
			
			-- buffer jump			
			if btn(4) then
				if btnp(4) then
					-- start buffer
					jb=0
				end
				jb=min(jb+1,8)
			end
			-- start jump if we haven't run out of coyote time
			-- and the buffer wasn't started too long ago
			if ct>0 and jb>0 and jb<6 then
				sfx(57)
				vy,jt,ct,ascend,plat=-1.5,0,0,true
			end
			-- keep ascending until jump time reaches buffer amount
			if ascend and jt<jb then
				vy-=0.35
				jt+=1				
			else
				jb,ascend=8
			end
			
			-- gravity
			local grav=abs(vy)<1 and 0.15 or (vy<0 and 0.2 or 0.15)
			vy=min(vy+grav,3.5)

			-- see if we should still be attached to the platform
			if plat then
				local nx,ny=self.x+vx+plat.vx,self.y+vy+plat.vy
				if not plat.solid or not (nx-5<plat.x+plat.w and nx+5>plat.x and
					ny-13<plat.y+plat.h and ny+1>plat.y) then
					plat=nil
				end
			end
			-- temporarily add platform velocity to player to check world collisions
			if plat then
				vx+=plat.vx
				vy+=plat.vy
			end
			
			-- collide with world
			local onground,hitceiling,mx,my
			self.x,self.y,mx,my,onground,hitceiling=collideworld(self.x,self.y,vx,vy,5,13)
			vx*=mx
			vy*=my
			
			-- check collision with platforms
			local nx,ny,prevplat=self.x+vx,self.y+vy,plat
			for p in all(platforms) do
				-- check if we are going to intersect with the platform this frame
				if p.solid and nx-5<p.x+p.w and nx+5>p.x and
					ny-13<p.y+p.h and ny>p.y then
					cancollidey=true
					if self.y-13<p.y+p.h and self.y>p.y then
						if self.x+5<=p.x-p.vx then
							self.x,vx,cancollidey=p.x-5,0
						elseif self.x-5>=p.x+p.w-p.vx then
							self.x,vx,cancollidey=p.x+p.w+5,0
						end
					end
					
					if cancollidey then
						-- check which side we were on before the intersection
						if self.y<=p.y-p.vy then
							-- landed on platform
							self.y,vy,plat,onground=p.y,0,p,true
						elseif self.y-13>=p.y+p.h-p.vy then
							-- hit bottom of platform
							self.y,vy,ascend,plat=p.y+p.h+13,0
							-- if p.block[1]==10 then
								-- squashdeath=true
								-- self:kill()
							-- end
						end
					end
					-- if p.block[1]==11 and plat==p then
						-- p:crumble()
					-- end
				end
			end
			
			-- collide with world
			self.x,self.y,mx,my=collideworld(self.x,self.y,vx,vy,5,13)
			
			-- coyote time
			ct=max(ct-1,0)
			if onground then
				ct=7
			end
			if hitceiling then
				-- hit ceiling so prevent jump from increasing
				ascend=false
			end
			if my==0 then
				plat=nil
			end
			-- adjust velocity if collided
			vx*=mx
			vy*=my
			
			-- move
			self.x+=vx
			self.y+=vy
			self.renderx=self.x
			-- remove platform velocity from player
			if plat then
				vx-=plat.vx*mx
				vy-=plat.vy*my
				self.y,self.renderx=plat.y,flr(plat.x+flr(self.x-plat.x)+0.5)
			end
			
			-- animate
			if ct<4 then
				-- jump/fall
				s,at=min(7+max((vy+1)*1.5,0)\1,9),1
			elseif vx==0 then
				-- stand
				if s>2 then
					s,at=1,16
				end
				at-=1
				if at<=0 then
					s,at=s%2+1,16
				end
			else
				-- run
				if s<3 or s>6 then
					s,at=3,10
				end
				at-=1
				if at<=0 then
					s,at=(s-2)%4+3,10
				end
			end

			-- check if the player has intersected the world (can only happen if crushed by platform)
			-- if is_solid(self.x-2,self.y-2) or is_solid(self.x+2,self.y-2) or
				-- is_solid(self.x-2,self.y-8) or is_solid(self.x+2,self.y-8) or
				-- is_solid(self.x-2,self.y-10) or is_solid(self.x+2,self.y-10) then
				-- squashdeath=true
				-- self:kill()
			-- end
			
			for p in all(pickups) do
				if self.x-7<p.x+8 and self.x+7>p.x and
					self.y-16<p.y+8 and self.y>p.y-2 then
					if p.hp then
						if self.hp>=hpmax then
							break
						end
						self.hp+=1
						sfx(9)
					elseif p.counter then
						p.counter[1]+=1
						if p.counter[1]%100==0 then
							hpmax+=1
							self.hp+=1
							msg={"extra heart for 100 gems!",180}
							music(0)
						end
						if p.msg then
							msg={p.msg,180}
							music(0)
						else
							sfx(8)
						end
					else
						sfx(62)
					end
					add(pickedup,del(pickups,p))
				end
			end
			
			for p in all(checkpoints) do
				if p!=checkpoint and
					self.x-7<p.x+8 and self.x+7>p.x and
					self.y-16<p.y and self.y>p.y-8 then
					savestate(p)
				end
			end
			
			for s in all(secrets) do
				if self.x<s.x+s.w and self.x>s.x and
					self.y-6<s.y+s.h and self.y-6>s.y then
					s.hide=min(s.hide+1,14)
					s.hide=s.hide==14 and 60 or s.hide
					if not s.block.found then
						secretsfound+=1
						s.block.found=true
					end
				else
					s.hide=max(0,s.hide-1)
				end
			end
			
			self.f,self.vy,hitflash=f,vy,max(hitflash-1,0)
			
			if self.x<levelx-4 then
				levelxi-=1
				loadlevel(levelxi,2)
			elseif self.x>levelw+132 then
				levelxi+=1
				loadlevel(levelxi,1)
			end
		end,
		draw=function(self)
			local plspr=plsprs[mid(1,s,#plsprs)]
			local w=plspr[3]
			if hitflash\8%2==0 then
				pal(12,13)
				if hitflash>=79 then
					pal(flashpal)
				end
				if showgunt>0 then
					local xo=s<7 and 1 or 0
					local yo=s<7 and 0 or 1
					if s>2 then
						sspr(plspr[1],plspr[2]+11,w,5,self.renderx-8,self.y-5,w,5,f)
						plspr=plsprs[1]
						sspr(plspr[1],plspr[2],w,12,self.renderx-(f and 8-xo or 8+xo),self.y-15-s%2-yo,w,12,f)
					else
						sspr(plspr[1],plspr[2],w,16,self.renderx-8,self.y-16,w,16,f)
					end
					spr(87,self.renderx+(f and -13+xo or 5-xo),self.y-9-s%2-yo,1,1,f)
				else
					sspr(plspr[1],plspr[2],w,16,self.renderx-8,self.y-16,w,16,f)
				end
				pal()
			end
		end,
		bounce=function(p,amounty,amountx)
			jt,jb,ct,ascend,vx,plat=0,7,0,true,amountx or vx
			vy=-amounty
		end,
		hurt=function(p)
			if hitflash<=0 then
				sfx(61)
				p.hp-=1
				hitflash,scrshake=89,10
				if p.hp<=0 then
					p:kill()
				end
				return true
			end
		end,
		kill=function(self)
			killplayert,killy,killvy,scrshake,currentmusic=120,self.y,-1,30,1
			music(currentmusic)
			--sfx(57)
		end
	}
end

function newplatform(x,y,block,cancrumble,tbl)
	local plat=add(tbl or platforms,{w=block[4]*8,h=block[5]*8,block=block,cancrumble=cancrumble,solid=true,
		update=function(p)
			if p.crumbletime then
				p.crumbletime=max(p.crumbletime-1,-1)
				if p.crumbletime>=0 then
					local pcols={5,6,1}
					for py=0,block[5]-1 do
						for px=0,block[4]-1 do
							newparticle(x+px*8+rnd(8),y+py*8+rnd(8),0,0,rnd(pcols),8,0.1)
							if p.crumbletime==0 then
								for i=0,7 do
									newparticle(x+px*8+rnd(8),y+py*8+rnd(8),rnd(0.2)-0.1,0,rnd(pcols),10+rnd(6),0.1)
								end
								p.solid=false
							end
						end
					end
				end
			else
				local nx=p.x+p.vx
				if p.vx<0 then
					if is_solid(nx,p.y) then
						p.vx=0
						p.x=nx\8*8+8
					else
						for plat in all(platforms) do
							if plat!=p then
								if plat.solid and nx<plat.x+plat.w and nx>plat.x and
									p.y<plat.y+plat.h and p.y+p.h>plat.y then
									p.vx=0
									p.x=nx\8*8+8
								end
							end
						end
					end
				elseif p.vx>0 then
					if is_solid(nx+p.w,p.y) then
						p.vx=0
						p.x=(nx+p.w)\8*8-p.w
					else
						for plat in all(platforms) do
							if plat!=p then
								if plat.solid and nx<plat.x+plat.w and nx+p.w>plat.x and
									p.y<plat.y+plat.h and p.y+p.h>plat.y then
									p.vx=0
									p.x=(nx+p.w)\8*8-p.w
								end
							end
						end
					end
				end
				local ny=p.y+p.vy
				if p.vy<0 then
					if is_solid(p.x,ny) then
						p.vy=0
						p.y=ny\8*8+8
					else
						for plat in all(platforms) do
							if plat!=p then
								if plat.solid and p.x<plat.x+plat.w and p.x+p.w>plat.x and
									ny<plat.y+plat.h and ny+p.h>plat.y then
									p.vy=0
									p.y=ny\8*8+8
								end
							end
						end
					end
				elseif p.vy>0 then
					if is_solid(p.x,ny+p.h) then
						p.vy=0
						p.y=(ny+p.h)\8*8-p.h
					else
						for plat in all(platforms) do
							if plat!=p then
								if plat.solid and p.x<plat.x+plat.w and p.x+p.w>plat.x and
									ny<plat.y+plat.h and ny+p.h>plat.y then
									p.vy=0
									p.y=(ny+p.h)\8*8-p.h
								end
							end
						end
					end
				end
				
				p.x+=p.vx
				p.y+=p.vy
			end
		end,
		activate=function(p,dir)
			if block[1]==68 then
				p.vy=dir*4
			else
				p.vx=dir*4
			end
		end,
		reset=function(p)
			p.x,p.y,p.vx,p.vy,p.solid,p.crumbletime=x,y,0,0,true
		end,
		save=function(p)
			-- make sure platform has finished moving
			while p.vx!=0 and p.vy!=0 do
				p:update()
			end
			block[2],block[3]=p.x\8+1,p.y\8+1
		end,
		crumble=function(p)
			if not p.crumbletime and cancrumble then
				block.broken,p.crumbletime=true,30
			end
		end,
		draw=function(p)
			if p.solid then
				drawblock(block,flr(p.x+0.5),p.y,p.crumbletime and p.crumbletime>0)
			end
		end
	})
	return plat
end

function newmonster(x,y,sp,block)
	-- boss music
	if sp[10] then
		nextmusic=14
	end
	-- sp indicies: hp;sprsize;walkanim;dizzyanim;bumpanim;shootanim;bombanim;bulletsprs;bulletsplashcol;isboss;bosshp;palt;bulletpal
	local vx,vy,spi,anmi,anmt,at,w,h,hitflash,hp,dizzyt,shoott,movet,touchdmg,shieldt,mcmirey,bombingrun,charge,f=0.4,0,1,3,0,8,sp[2][1]*4,sp[2][2]*8,0,sp[1][1],0,0,300,not sp[6],0,y-33
	if sp[11] then
		vx=-0.4
	end
	add(monsters,{x=x,y=y,w=w,h=h,block=block,hp=hp,maxhp=hp,isboss=sp[10],bosshp=sp[11] and sp[11][1],
		update=function(p)
			if abs(p.y-player.y)>160 then
				return
			end
			if anmt>0 then
				anmt-=1
				if anmt%8==0 then
					spi=min(spi+1,#sp[anmi])
				end
				if anmt==0 then
					if not p.isboss then
						f=vx<=0
					end
					anmi,at,spi=3,8,1
				end
			else
				at-=1
				if at<=0 then
					spi,at=spi%#sp[anmi]+1,8
				end
			end
			
			if not boss or dizzyt>0 then
				-- fall
				vy=min(vy+0.1,4)
			end
			
			-- collide with floor
			if is_solid(p.x,p.y+vy) then
				p.y,vy=(p.y+vy)\8*8,0
			end
			
			-- move
			p.y+=vy
			
			if dizzyt==0 then
				shoott=max(shoott-1,0)
				
				if p.isboss then
					if p.hp>0 then
						boss,touchdmg,recharge=p,true
						-- boss logic
						if player.x>12 and player.x<2020 then
							movet=max(movet-1,0)
							local playerdist=player.y-p.y-4
							if bombingrun==1 then
								playerdist=940-p.y
								if p.y<=940 then
									bombingrun=2
									p.x,vx,vy=p.x\1,f and -1 or 1,0
								end
							end
							if bombingrun==2 then
								if (p.x-5)%16==0 then
									newbomb(p.x,p.y-16,p)
								end
							end
							p.x=mid(p.x+vx,p.isboss[1],p.isboss[2])
							if charge then
								p.x,charge=charge+rnd(5)-2,movet>0 and charge
							elseif vx<0 then
								vx,spi=p.bosshp and vx or max(vx*1.3,-4),min(spi,min(2,#sp[anmi]))
								if p.x==p.isboss[1] then
									f,movet,vx,bombingrun=false,300,0
								end
							elseif vx>0 then
								vx,spi=p.bosshp and vx or min(vx*1.3,4),min(spi,2)
								if p.x==p.isboss[2] then
									f,movet,vx,bombingrun=true,300,0
								end
							elseif anmi==3 and shoott==0 and abs(playerdist+6)<10 then
								if movet==0 and (p.y>990 or p.y<970) then
									anmi,spi,anmt,shoott,vy=6,1,60,180,0
									if p.bosshp then
										bombingrun=1
									else
										vx,movet,charge=f and -0.03 or 0.03,40,p.x
									end
								else
									if p.bosshp then
										anmt,shoott=15,30 --25+rnd(15)
										sfx(25)
									else
										anmt,shoott=24,37 --40+rnd(20)
										sfx(6)
									end
									newbullet(p.x-8,p.y-4,f and -3 or 3,sp[8],sp[9][1],p,sp[13],2,f)
									anmi,spi=6,1
								end
							else
								vy=mid(vy+min(playerdist/abs(playerdist)*0.15,0.15),-1.25,1.25)
							end
						else
							p.y=y+sin(framet/100)*2+2.5
						end
						
						if mcmireoffset then
							mcmirey=min(mcmirey+2,p.y-33)
						else
							mcmirey=p.y-33
						end
					else
						p.deadt-=1
						if p.deadt>0 then
							if p.deadt%20==0 then
								particleburst(p.x-w+rnd(w*2),p.y-rnd(h),{9,10},10)
								sfx(59)
							end
						else
							-- gameover
							nextstate=ending
						end
						vy,mcmirey=min(vy+0.1,4),max(mcmirey-1.5,700)
						newparticle(p.x+(f and 0 or -4)+rnd(3),mcmirey+11,0,1,9,12,0)
					end
				else
					-- normal enemy logic
					
					-- shoot
					local playerdist,dir=p.x-player.x,f and -1 or 1
					if sp[6] and shoott==0 and abs(p.y-player.y)<12 and playerdist/abs(playerdist)==-dir and abs(playerdist)<64 then
						newbullet(p.x+dir*2,p.y-h/3,dir*1.25,sp[8],sp[9][1],p,sp[13])
						sfx(7)
						anmi,spi,anmt,shoott=6,1,30,90
					end
					
					-- if walking
					if anmi==3 then
						-- collide/turn
						local turned=false
						local side=vx>0 and p.x+w or p.x-w-1
						if is_solid(side,p.y-2) or not is_solid(side,p.y+2) then
							vx,f,turned,at=-vx,not f,true,0
						end
						for plat in all(platforms) do
							if not turned and plat.solid then
								if side<=plat.x+plat.w and side>=plat.x and
									p.y<=plat.y+plat.h and p.y>=plat.y then
									vx,f,at=-vx,not f,0
								end
							end
						end
						
						-- move
						p.x+=vx
					end
				end
				
				-- collide with player
				if p.hp>0 and player.x+5>p.x-w and player.x-5<p.x+w and player.y>=p.y-h and player.y-12<p.y then
					-- jump on head
					if not boss and player.y<=p.y-h+3.5 then
						if sp[5] then
							sfx(58)
							player.y,anmi,spi,anmt,vy=p.y-h-1,5,1,30,-1
							player:bounce(3)
						elseif player.vy>0 then
							sfx(56)
							vy=-1.5
							dizzyt=sp[6] and 30 or 300
							player:bounce(1.5)
						end
					-- touch player
					elseif not killplayert then
						if sp[5] then
							sfx(58)
							if player.x<=p.x then
								player:bounce(0,-2)
								f,vx=true,0.4
							else
								player:bounce(0,2)
								f,vx=false,-0.4
							end
							if anmt==29 then
								anmt=2
							else
								anmi,spi,anmt=5,2,30
							end
						elseif touchdmg and player.x+3>p.x-w and player.x-3<p.x+w then
							player:hurt()
						end
					end
				end
			elseif p.bosshp then
				if dizzyt<50 then
					mcmirey=min(mcmirey+1,p.y-33)
				else
					mcmirey=max(mcmirey-1.5,915)
					newparticle(p.x+(f and 0 or -4)+rnd(3),mcmirey+11,0,1,9,12,0)
				end
				recharge,mcmireoffset=1-dizzyt/240,mcmirey!=p.y-33
				if dizzyt==1 then
					sfx(55)
				end
				if dizzyt%24==0 then
					particleburst(p.x-w+rnd(w*2),p.y-rnd(h),{13},8)
				end
			end
			
			shieldt,hitflash,dizzyt=max(shieldt-1,0),max(hitflash-1,0),max(dizzyt-1,0)
			p.dizzy=dizzyt
		end,
		hurt=function(p,amount)
			local canhurt=not (sp[5] and dizzyt>0)
			if p.bosshp then
				if dizzyt==0 then
					p.bosshp-=amount or 1
					shieldt=16
					if p.bosshp<=0 then
						dizzyt,p.bosshp,movet,vy,shieldt,shoott=240,sp[11][1],300,-2,24,40
						sfx(5)
					end
					return true
				else
					canhurt=amount
					if amount then
						p.hp-=amount
						hitflash,dizzyt=8,1
					end
				end
			elseif canhurt then
				p.hp-=amount or 1
				hitflash=4
				if sp[14] then
					f=p.x>player.x
					vx,shoott=f and -0.4 or 0.4,max(10,shoott)
				end
			end
			if p.hp<=0 then
				if sp[5] then
					vy=-1.5
					dizzyt,p.hp=300,p.maxhp
				else
					local delete=not p.bosshp
					particleburst(p.x,p.y-h/2,{8,3,7})
					
					if boss then
						platforms[1]:activate(-0.05)
						sfx(59)
						music(24,0,3)
						p.deadt,boss=300
					end
					
					if delete then
						add(monstersdead,del(monsters,p))
					end
				end
			end
			return canhurt
		end,
		draw=function(p)
			if shieldt>0 then
				local cols={7,13,13}
				oval(p.x-w-3,p.y-h-10,p.x+w+3,p.y+4,cols[shieldt%3+1])
			end
			local flipx,flipy,si=f,dizzyt>0,sp[anmi][spi]
			if flipy then
				if sp[4] then
					si,flipy=dizzyt<24 and sp[4][3-dizzyt\12] or sp[4][1]
				elseif dizzyt<64 then
					flipy,flipx=(dizzyt+8)%16<8,dizzyt%16<8
					if dizzyt<24 then
						flipx=dizzyt%8<4
					end
				end
			end
			if p.bosshp then
				local i,my=dizzyt>0 and (dizzyt<60 and 14 or 12) or 6,dizzyt>0 and sin(dizzyt/50)*1.5+0.5 or 0
				spr(184,p.x-4,mcmirey+6+my)
				pal({0,0,8,4,5,6,7,0,9,0,11,1,1})
				spr(i,p.x-8,mcmirey+my,2,2,flipx)
				pal()
			end
			if sp[12] then
				paltblue()
			end
			if hitflash>0 then
				pal(0,7)
				pal(flashpal)
			end
			spr(si,p.x-w,p.y-h,sp[2][1],sp[2][2],flipx,flipy)
			pal()
			if shieldt>12 then
				ovalfill(p.x-w-3,p.y-h-10,p.x+w+3,p.y+4,7)
			end
		end
	})
end

function newbullet(x,y,vx,sp,splashcol,owner,palette,sw,f)
	local s,at,t=1,4,120
	add(bullets,{
		update=function(p)
			t-=1
			at-=1
			if at<=0 then
				s,at=(s+1)%#sp+1,4
			end
			local delete=is_solid(x+vx,y)
			for plat in all(platforms) do
				if plat.solid then
					if x+vx<=plat.x+plat.w and x+vx>=plat.x and y<=plat.y+plat.h and y>=plat.y then
						delete=true
					end
				end
			end
			x+=vx
			if owner==player then
				for m in all(monsters) do
					if x<=m.x+m.w and x>=m.x-m.w and y>=m.y-m.h-3 and y<=m.y then
						delete=m:hurt()
						break
					end
				end
			elseif not killplayert and x<=player.x+4 and x>=player.x-4 and y>player.y-15 and y<player.y+3 then
				delete=player:hurt()
			end
			if delete or t<=0 then
				del(bullets,p)
				if delete then
					for i=0,10 do
						newparticle(x-vx,y,rnd(2)-1,-rnd(2)+0.5,splashcol,10+rnd(10),0.1,true)
					end
				end
			end
		end,
		draw=function(p)
			pal(palette)
			spr(sp[s],x-4,y-4,sw or 1,1,f)
		end
	})
end

function newparticle(x,y,vx,vy,c,t,g,nonsolid)
	add(particles,{x=x,y=y,vx=vx,vy=vy,c=c or 8,st=t or 60,t=t or 60,g=g or 0.2,nonsolid=nonsolid,
		update=function(p)
			p.vy=min(p.vy+p.g,7)
			
			-- if particle is solid then bounce
			if not nonsolid then
				if (p.vx>0 or p.vx<0) and is_solid(p.x+p.vx,p.y) then
					p.vx=-p.vx*0.75
					p.vy*=0.9
				end
				if (p.vy>0 or p.vy<0) and is_solid(p.x,p.y+p.vy) then
					p.vy=-p.vy*0.75
					p.vx*=0.9
				end
			end
			
			p.x+=p.vx
			p.y+=p.vy
			
			-- delete when its timer expires
			p.t-=1
			if p.t<=0 then
				del(particles,p)
			end
		end,
		draw=function(p)
			local s=flr(p.t/p.st+0.5)
			rectfill(p.x,p.y,p.x+s,p.y+s,c)
		end
	})
end

function newbomb(x,y,owner)
	local t,vy=90,0
	add(bombs,{
		update=function(b)
			t-=1
			vy=min(vy+0.1,4)
			if is_solid(x-3,y+vy) or is_solid(x+3,y+vy) then
				y,vy=(y+vy)\8*8,0
			end
			for plat in all(platforms) do
				if plat.solid and x-3<plat.x+plat.w and x+3>plat.x and y+vy>plat.y and y+vy<plat.y+plat.h then
					y,vy=(y+vy)\8*8,0
				end
			end
			y+=vy
			if t==0 then
				for plat in all(platforms) do
					if plat.solid and plat.cancrumble and x-15<plat.x+plat.w and x+15>plat.x and y-15<plat.y+plat.h and y+7>plat.y then
						plat:crumble()
					end
				end
				if not killplayert and x-8<player.x+4 and x+8>player.x-4 and y+4>player.y-12 and y-12<player.y+3 then
					player:hurt()
				else
					for m in all(monsters) do
						if m!=owner and x-11<=m.x+m.w and x+11>=m.x-m.w and y+7>=m.y-m.h-3 and y-14<=m.y then
							m:hurt(4)
						end
					end
				end
				sfx(59)
				scrshake=45
				particleburst(x,y-4,{8,9,10})
			elseif t<=-30 then
				del(bombs,b)
			elseif t>0 then
				newparticle(x+4,y-8,-1+rnd(2),-1+rnd(2),10,8,0,true)
			end
		end,
		draw=function(b)
			if t>0 then
				ovalfill(x-4,y-8,x+3,y-1,0)
				spr(89,x-4,y-8)
			else
				local si=171+-t\6
				spr(si,x-8,y-8,1,2,true)
				spr(si,x,y-8,1,2)
				spr(si,x-6,y-17,1,2,true,true)
				spr(si,x+2,y-17,1,2,false,true)
			end
		end
	})
end

function particleburst(x,y,cols,t)
	t=t or 20
	for i=0,25 do
		newparticle(x,y,-1+rnd(2),-rnd(2.5),rnd(cols),t+rnd(t),0.1)
	end
end

-->8
-- map

function newgame()
	--2032,920 --2028,792 --380,1000 --8,952 --8,920
	menuitem(1,"go to checkpoint",function() loadlevel() end)
	levelxi,inv,gems,pages,gun,bomb,secretsfound,checkpointhp,startx,starty=3,{},{0},{0},{0},{0},0,3,380,1000
	loadlevel(levelxi)
end

function savestate(cp)
	local start=cp or player
	-- save pickups
	for p in all(pickedup) do
		if p.key then
			del(inv,p)
			add(inv,p)
		else
			del(pickedup,p)
		end
		p.block.pickedup=true
	end
	-- save monsters
	for m in all(monstersdead) do
		m.block.dead=true
	end
	-- save switches
	for s in all(switches) do
		s.block.dir,s.block.unlocked=s.d,not s.locked
	end
	-- save platforms
	for p in all(platforms) do
		p:save()
	end
	checkpointhp,checkpoint,startx,starty=hpmax,cp,start.x,start.y
end

function loadlevel(lx,entrydir)
	local hp=checkpointhp
	if entrydir then
		savestate()
		hp,pickedup=player.hp,{}
	else
		-- reset pickups
		for p in all(pickedup) do
			if p.counter then
				p.counter[1]-=1
			end
		end
	end
	
	memset(0x8000,0,0x7fff)
	local levelindex=levelmap[lx or levelxi]
	particles,pickedup,bullets,monstersdead,bombs,checkpoints,hpmax,bgcol,pickups,platforms,switches,monsters,secrets,breakables,keyi,locki,nextmusic,boss,recharge={},{},{},{},{},{},checkpointhp,levelbgcols[levelindex],{},{},{},{},{},{},levelindex*10,levelindex*10,levelmusic[levelindex]
	-- actually load stuff
	for lb in all(levels[levelindex]) do
		local x,y,bsi=(lb[2]-1)*8,(lb[3]-1)*8,lb[1]
		local canplot,pu=bsi<64,not lb.pickedup
		if bsi==0 then
			levelx,levely=lb[2]*8-8,lb[3]*8-8
			levelw,levelh=levelx+lb[4]*8-128,levely+lb[5]*8-128
		elseif bsi==14 or bsi==15 then
			-- lasers
		elseif bsi>=64 and bsi<=66 then
			-- secret
			add(secrets,{x=x,y=y,w=lb[4]*8,h=lb[5]*8,block=lb,hide=0})
		elseif bsi==67 then
			-- breakable block
			if not lb.broken then
				newplatform(x,y,lb,true,breakables)
			end
		elseif bsi==68 or bsi==69 then
			-- platform
			newplatform(x,y,lb)
		elseif bsi==70 or bsi==71 then
			-- switch
			local dir=lb.dir or (bsi-70)*2-1
			add(switches,{x=x,y=y,d=dir,di=dir,block=lb})
		elseif bsi==72 then
			-- lock
			if not lb.unlocked then
				add(switches,{x=x,y=y,d=-1,di=-1,locked=true,lock=locki,block=lb})
			else
				add(switches,{x=x,y=y,d=lb.dir,di=lb.dir,block=lb})
			end
			locki+=1
		elseif bsi==73 then
			-- key
			if pu then
				add(pickups,{x=x,y=y-2,s=72,key=keyi,block=lb})
			end
			keyi+=1
		elseif bsi==74 then
			-- gem
			if pu then
				add(pickups,{x=x,y=y-2,s=104,block=lb,counter=gems})
			end
		elseif bsi==75 then
			-- checkpoint
			add(checkpoints,{x=x+4,y=y+8})
		elseif bsi==76 then
			-- heart
			if pu then
				add(pickups,{x=x,y=y-2,s=85,block=lb,hp=true})
			end
		elseif bsi==77 then
			-- gun
			if pu then
				add(pickups,{x=x,y=y-2,s=87,block=lb,counter=gun,msg="you got the raygun!"})
			end
		elseif bsi==78 then
			-- bomb
			if pu then
				add(pickups,{x=x,y=y-2,s=89,block=lb,counter=bomb,msg="you got bombs!"})
			end
		elseif bsi>=79 then
			-- monsters
			if not lb.dead then
				newmonster(x,y+8,monsterdefs[bsi-78],lb)
			end
		end
		
		if canplot then
			drawblock(lb)
		end
	end
	for b in all(breakables) do
		add(platforms,b)
	end
	for k,s in pairs(switches) do
		s.col=switchpals[(k-1)%#switchpals+1]
		if s.lock then
			for pu in all(pickups) do
				if s.lock==pu.key then
					pu.col=s.col
				end
			end
		end
	end
	if entrydir==1 then
		startx,starty=levelx+8,player.y
	elseif entrydir then
		startx,starty=levelw+120,player.y
	end
	if nextmusic!=currentmusic then
		currentmusic=nextmusic
		music(currentmusic,0,3)
	end
	newplayer(startx,starty,player and player.f,hp)
	for p in all(inv) do
		if p.key then
			add(pickedup,p)
		end
	end
	-- reset switches
	for s in all(switches) do
		s.d,s.locked=s.di,s.lock
	end
	-- reset platforms
	for k,p in pairs(platforms) do
		p.col=not p.cancrumble and platpals[(k-1)%#platpals+1]
		p:reset()
	end
end

function drawblock(block,x,y,jiggle)
	local blocki=block[1]
	if blocki>63 then
		blocki-=42
	end
	local tiledef,gridx=tiledefs[blocki],block[2]-1
	if not tiledef then
		return
	end
	srand(block[2]+block[3])
	if blocki==1 or blocki==8 or blocki==9 or (blocki>=16 and blocki<=18) then
		drawbricks(block,tiledef)
	else
		-- draw each row of the block
		for row=1,block[5] do
			local gridy,tiledefi=row+block[3]-1,row==block[5] and #tiledef or min(min(row,2),#tiledef)
			-- draw row
			drawrow(gridx,gridy-1,block[4]-1,tiledef[tiledefi],x,y,jiggle)
			y=y and y+8
		end
	end
end

function drawrow(gridx,gridy,w,tilerow,x,y,jiggle)
	for i=0,w do
		local rowi=i==w and #tilerow or min(min(i+1,2),#tilerow)
		drawtile(gridx+i,gridy,x,y,rnd(tilerow[rowi]),jiggle)
		x=x and x+8
	end
end

function drawtile(gridx,gridy,x,y,spri,jiggle)
	if spri==0 then
		return
	end
	if x then
		if jiggle then
			srand(framet)
			x+=rnd(3)\1-1
			y+=rnd(3)\1-1
		end
		spr(spri,x,y)
	else
		mset(gridx,gridy,spri)
	end
end

function drawbricks(block,tiledef)
	local mx,my,w,h=block[2]-1,block[3]-1,block[4],block[5]
	
	if #tiledef==1 and #tiledef[1]==1 then
		for i=1,min(#tiledef[1][1],w) do
			mset(mx+i-1,my,tiledef[1][1][i])
		end
		return
	end
	
	local size=w*h
	for i=0,size-1 do
		mset(mx+i%w,my+i\w,0)
	end
	if w>1 and h>1 then
		if #tiledef>2 then
			for x=0,w-1 do
				mset(mx+x,my,x==w-1 and tiledef[3][3][1] or tiledef[3][min(x+1,2)][1])
			end
		end
		local it=size\(#tiledef[2]>1 and 16 or 1)
		for i=0,it do
			local x,y=mx+rnd(w-1)\1,my+rnd(h-1)\1
			if canbig(x,y,2,2) then
				local tile=rnd(tiledef[1])
				for j=0,3 do
					mset(x+(j%2),y+(j\2),tile[j+1])
				end
			end
		end
		if #tiledef[2]>1 then
			for i=0,size do
				local x,y,dir=mx+rnd(w-1)\1,my+rnd(h-1)\1,rnd(2)\1
				local ti,tin=mget(x,y),mget(x+(dir+1)%2,y+dir)
				if ti+tin==0 then
					local length=2+rnd(3)\1
					for j=0,length do
						mset(x,y,tiledef[2][dir+1][min(j+1,2)])
						x+=(dir+1)%2
						y+=dir
						if x-mx==w or y-my==h or mget(x,y)!=0 then
							break
						end
					end
					mset(x-(dir+1)%2,y-dir,tiledef[2][dir+1][3])
				end
			end
		end
	end
	for x=mx,mx+w-1 do
		for y=my,my+h-1 do
			if mget(x,y)==0 then
				mset(x,y,rnd(tiledef[2][#tiledef[2]]))
			end
		end
	end
end

function canbig(x,y,w,h)
	for i=0,w*h do
		if mget(x+(i%w),y+(i\w))!=0 then
			return false
		end
	end
	return true
end

-->8
-- helpers

function collideworld(x,y,vx,vy,w,h)
	local mx,my,r,l,t,b,onground,hitceiling=1,1,x+vx+w,x+vx-w,y+vy-h,y+vy
	-- only check collision in direction we are moving
	if vx<0 and (is_solid(l,y-1) or is_solid(l,y-7) or is_solid(l,y-h+1)) then
		x,mx=flr((l+8)/8)*8+w,0
	end
	if vx>0 and (is_solid(r,y-1) or is_solid(r,y-7) or is_solid(r,y-h+1)) then
		x,mx=flr(r/8)*8-w,0
	end
	if vy>0 and (is_solid(x-w+1,b) or is_solid(x+w-1,b)) then
		-- hit the floor so set onground to true
		y,my,onground=flr(b/8)*8,0,true
	end
	if vy<0 and (is_solid(x-w+1,t) or is_solid(x+w-1,t)) then
		y,my,hitceiling=flr((t+8)/8)*8+h,0,true
	end
	return x,y,mx,my,onground,hitceiling
end

function is_solid(x,y)
	return fget(mget(x\8,y\8),0)
end

-->8
-- data

switchpals,platpals,flashpal,bluehearts,allblacks,secrpfill,pickupsprs,plsprs,psdata={split"2,1,9,4,8,6,7,8,9,10,10,12,13,14,15",split"13,1,6,4,12,6,7,8,9,10,7,12,13,14,15",split"5,1,11,4,3,6,7,8,9,10,7,12,13,14,15",split"4,1,10,4,9,6,7,8,9,10,7,12,13,14,15",split"1,1,13,4,2,6,7,8,9,10,14,12,13,14,15"},{split"1,2,3,4,2,8,9,8,9,10,11,12,13,14,15",split"1,2,3,4,13,12,6,8,9,10,11,12,13,14,15",split"1,2,3,4,5,3,11,8,9,10,11,12,13,14,15",split"1,2,3,4,4,9,10,8,9,10,11,12,13,14,15",split"1,2,3,4,1,2,13,8,9,10,11,12,13,14,15"},split"7,7,7,7,7,7,7,7,7,7,7,7,7,7,7",split"1,0,1,1,1,1,13,1,1,1,1,1,1,2,1",split"0,0,0,0,0,0,0,0,0,0,0,0,0,0,0",split"0,-32736,-23131,-16401,-1",{split"24,64,11,11",split"35,64,8,11",split"43,64,6,11"},{},split("0,0,16,8;16,0,16,8;32,0,16,8;48,0,16,8;64,0,16,8;80,0,16,8;96,0,16,8;48,0,16,8;112,0,16,8;0,16,16,8",";",false)
-- level world map
levelmusic,levelbgcols,levelmap,binlens,leveldata=split"18,36,36,36,48,24",split"12,0,0,0,15,12",split"6,5,1,2,3,4",split"1778,79,99,2095,33",{}
add(leveldata,"000101fe7f0400251d1604002f2408040036230f0e322903061140290401112f300401112e2804011255320301113831040103001e240e0e3537030713444608011346590d0112864103011172400401127f40030111784104010e813f06030e6c3f08030e6a33310d0eb73b050e0eba3e04020ed12e01020ed229170a0ec14105130ea8370d090e0160120904c9790b08126b49030140cf291a0a11754a04010ebb54110d0ea84011150e7f49140848a67545a57703010eac710b0d0eb77808060ef4620a0e44b379010347b373477d7d47a27544807a010445a17703010682750404123367030113a868070113ca730901132c7d190113e17d0b0113857d22010e7d5c020a0e6a4b150b0e7763060a0eeb6106030ee15915080ef875080602bf710b10037e72080403c9740b020685750b0301f1700f0506d37b0a0606dc7e110305f4780c0901ee74030107d777030107e666030101d96c0f0401f969070701f66d030201f15e0a0801fe5e020b40f962050707df69030101eb64060201ec7b090602e57704024cd8794afc6701e860040101e659020801f6590a0507d866030102cb5f070906d16305054fe16b4fd96b4fe47d4fd07350c47005b773090402a76909070290690a054faa6850877406996c060207a26b020108ab6e030609b36f050209ae6c050509b274070208b27601035097684db97b0bb87c030509bb7e040308b476010308b5760c0208bf78040909b47e040308b57103030aa17607010bab7a02024f9a7d4fa27d038c7c070506927e180307876e0301058d6c040249f45d08a477010150837d09a77c0d054ab17b4a7f6b02727b04060d757e180302607a05070d647d0f040767760301075f74050107687003010251720a0202457b07060d4b7d16044f4c7c073e7403015054714f6a7c4a576f4a546f4c696f4a59794a3f734a687502367c04050d397e0d03042276080b07367503014a377407447703014a4576031c680e0a412272080405006823194a26744a24744f577c4a55794a51790a796c0a010977690204437d6801040875640207097c660302087f6203060a72630701087f5c06060976550b07096a60090308662d04354ab56e4aac654a96650ca47801060c775c01070c735a01090a6a5c04010a725904014afc654afc6301fb5e03044aee634ae95e4ad9654ae765516e5f517458516b5b06296a0608062e6a070506297a03070d2b7e0c030f306f01040f2e7201030f316f0102102c72020110326f02010f2b7201021134710401112c770401113e7004011142670401114874040111596a0401114f6c0401113b68040111616e0401116c6a04011171700401125d70030112526e0301124c720301123378030112376f03011241710301125a760301126b6b0301126b740301127773030113467a0501136b7c050113767d050113b87207011391680601129a640301128e660301128661030112b062030112c166030112bb680301118b640401119c65040111a4610401118469040111b666040111c36a040111b96c04010fe16101030fe46101020fed6601030ff06601050ff266010310ee66020110a970020110e761020110e57002010fe37001030fe070010210dc70020113d47a070110897802010f867801020f88780103106075020112646c030112456a0301119360040111b2600401109a6e0201108f6e02010fa87001020f9d6e01020f996e01040f976e01030f8e6e0102097e510304086a4f100209814d080f086a2d05110e6a4229070e714901020e774908024f407d10267202010f257201020f237201034a2b791162670401124c680301114e6704014ad3614ad35e4ae95c4ae95a4aaf7b057c7203074a816b017e75020501817502050180750101017b7e08030e8076010402957304050f627501024a62734a60730c6c5d01030e6a5603020e705602010e7c5c01030e7b6202010e6a58010145f66f030147f76c07da6003014adb5e4adb5b01e05d060401c63c3a1d40e05906044ae45b4ae25b01d15904030fd65901040fd95901020fde59010310dc5902010fd25c0102074571030107406d030107396c0301114963040111314f040111355804011133630401112d5c0401112e55040111286104011235510301124661030112476503011231620301123860030112265e030112215f03014a466f0909640e050a005f14010a105c04010c105d03020c0b5d03020c065d03020c015d03020b0e5c02030a0b5c03010a065c03010a005c04010b095c02030b045c0203091766050308003f141d131c670d01132a690a0112185b0301111e5a040111165c0401111a60040112155703011125590401122b5b03011238570301125461030111566304010a6d4e0d010b6a4c0303527a5409894a0a0c426f3511094a91464a85484a85464a6b5f4a75624a7d654a7f5001b961140301ca5d040401c248041601c664060201b75f080201b1530a0c01bf5b030101bb58020101c055020101b745070201a8550906019b2c0d2f0ecc5902010ecc5b010243c65d040110cf5902010fce5901020ef26e02020ef36a01030ef36601010ef67702010ef77501014a3a6a4a19644a146253f57753b25201a84b070301bd4b05020e6a3f020c54714d4af27a4af2774a31684a2d684a27664aaa654a93654a416b4a23664a1f66072c640401073160030143445701030243470a10064c530502064c4d0302055923082f0d575003020458510a0e0554560509053f5a160505395d0702122a53030105563f0404055550040208612d05330751490301074e410201023c4008130d4347010c0747430201133a5c05010ece7605030dc974010d0ec776080541c6760e054acc794ac8794aca774ace7709006402050b036402040b0664020408026807020809690402080e690201081569030149332e496b4b49aa4a01a845060201af42080501ad42020101ad43010201b73f060201a83e090101b43b030701c342030101a82c060b01ab3a080101be3b030101ca39050301cf2f040d01c235050101b835050301b3380703019b1e3e0e01ae32050201c932030101bd2f080101bb2c020401d333160901d62c030401dc2d070301e630030301e91e171e01d91e100b0eae3404020eae3606010eba3a01010ebc3d01010ec43f02020ebd2c09030ec62c01010fce2c01020fcd2c01050fcb2c01030fb92c01020fb12c01030faf2c01020fbd3001020fbf3001040fc030010310c230020110b62c020110ba38020110ca33020143a83a030151b9444fb93e4fc03a51cc384fb63751ac394fb0414fc32e51b1314fe1324fd8324add2c4ae12c4cdf2c4ae72e4ae72b4ada2e4ada2b4abe2e4ac02e4ac5344aca314abf3a4ab24144ae47010447aa44480a63480d6348106344026001044405600104440860010401ab5103014aae544aaa544cac5043b13e03014fab3d0ebf5002040ebd5302010eb94902020eb94c01020eb95201010ebf4801020ec04d01010ec04601050ec04301020ebc4201010ec340010110bd4d02010fbf4d01024ab8444ab83e4ac3344caf314aa93d4abc574ac0544ac05a0a6a5603014c6b5543794b01030b79470204086d451702436a4403010b704102030b8341020354794308733d030108763a0a0408933508210e7a3f01030e8d400602086f2d2c08098f4704030a6d441d010a8f41040108803513074a91404a7e374a7c394a7a374a78394a7637517e3951854c528b49502b694f246743126001044c573e5147465156554f4a594f4e5951564f06223c0c090d2d401003133b3f09010a4138030109313e0a030b373902020b3439020208364104030832410202083541010143363703020834370202083529040e0c423901070a563805010a483503010a4f350301084723140c08582f050308572f0101085a320202085b2d01020b452c020208432304090c492f01060c502f0106455639030147573747393d44363a01040a453c03010c462e010e09312f040706223505020a2a3203010a2a3803010c2b3301050c2b3901030a3236030108311e0c0b083929030308392c010206231e060b0e1c2c07030e10260f06410f2615094a192a4a17284c152a4a13284a112a51172b51253b4a25344a2b314a2b374a42374f4f34513c3f4f2a374f2c310f242901020f252901040f233701030f2e4301030f2f4301020f354301040f3b430102103043020110262902010f584301040f574301020f425301020f415301040f3f530103103d5302010f3d5f01030f3c5f0102103a5f020111374504011231470301112a46040111412f04011240300301123d2c03011249380301114b39040111513c0401124a3d0301123c340301122c2a030112252e030111272d0401122a250301114a3004015051484a52480f415f010210425f0201104e5f02010f4d5f01020f4a5f01030f535f01020f525f010408593b01010b593902020f253701024f465908593701010f4d5501020f57520102104e55020110595f02015083714a913d4a91434f473b4bc4604b7c6b4b45594bf45d4b332e4b6b4b4baa4a4bb97b4ac4404ac43d4ac4474ac4444a7d624a7d5f4a25314a252e4a4e524a4e4c4a574d4a574a4a57474a57444a786801f57d030401fb78050401fd7c030501fc7d010101fa7a010101f77b010101f57a020301f87e0503")


tiledata=split(
"64,65,80,81;96,97,112,113;98,99,114,115;100,101,116,117;102,103,118,119$66,82,67,68,84!128;129,130,131,132;133$144,160;145,145,145,161,146,147,162,163;149$176;177,178,179,180;181!128;129,130,131,132;133$144,160;145,145,145,161,146,147,162,163;149$144,160;145,145,145,161,146,147,162,163;149!144,160;145,145,145,161,146,147,162,163;149$144,160;145,145,145,161,146,147,162,163;149$176;177,178,179,180;181!128;129,130,131,132;131,132$144,160;145,145,145,161,146,147,162,163;145,145,145,161,146,147,162,163$176;177,178,179,180;178,179!131;129,130,131,132;133$145,145,145,161,146,147,162,163;145,145,145,161,146,147,162,163;149$178,179;177,178,179,180;181!134;135,136,137,138;139!150,151,182,183;152,153,168,169;110,111,126,127;150,151,168,169$123,108,124;109,107,125;69,184,186!150,151,182,183;152,153,168,169;110,111,126,127;150,151,168,169$123,108,124;109,107,125;69,184,186$123;108;124!123;108;124!150;109;151$166;107;167$182;125;183!154$170!131;129,130,131,132;131,132$145,145,145,161,146,147,162,163;145,145,145,161,146,147,162,163;145,145,145,161,146,147,162,163$178,179;177,178,179,180;178,179!226!105$105$106!121,122!140,141,142,143!157,158,159!0,0,198,199!224!225!66,82,67,68,84,83,83,83,83,83!144;145,145,161,161,148,164;149,165!184,185,185,186,69!120!69!69",
"!",false)
__gfx__
0000000dddd000000000000000000000000000dddd0000000000000000000000000000dddd0000000000000000000000000000dddd0055500000000000000000
000000daa3ad00000000000dddd0000000000daaa3d00000000000dddd00000000000daa3ad000000000000dddd000000000666a3ad055500000000dddd00000
00000daaaa3ad000000000daa3ad00000000daaaaa3d000000000daa3ad000000000daaaa3ad0000000000daaa3d00000000666aa3ad0550000000daa3ad0000
00000daaaa3ad00000000daaaa3ad0000000daaa666d00000000daaaa3ad00000000daa6666d066600000daaaaa3d000000056666665055000000daaaa3ad000
000005aa6666500000000daaaa3ad00000005aa6717005550000daa6666d000000005a671710066600000daa6666d0000000566717105550000005aa66665000
000005a671710000000005aa6666500000005a677775055500005a67171000000000567777750066000005a6771700000000522777755500000055a671710000
0000005777775000000005a671710000062225777775005500005677777500000055557777752666000005677777500000005227777550000062225777775000
00022225777550000000005777775000062222555555555500000577777500000555525552222660000005577777506600000225555200000062222577755000
00622222555200000002222577750055066002222225555500000255555005500550022222222000000055555555006600000222222200000066222255550000
00660022222250550062222255525055066602222200000000002226622505500555002222200000000055222222266600000022222200000066622222220000
006660222225555500660022222555550666022222000000000022666225555005550022222000000000552222222660000000022cccc0000066602222200000
0066602222205555006660222220550000000111ccc000000000666662555500000780ccc1100000000000222220000000000001ccccc00007777cccc1100000
000000ccc1100000006660ccc1100000052101110ccc0000000052111150000000788ccc01110000000078222200000000000001100880000008cccc11100000
00000ccc0111000000000ccc011100000521111000ccc0700000521cc00000000070ccc000111050000788cccc00000000005211100777700000ccc001110500
000088800022000000008880022200000501110000088870000550088000000000000c000001225000070ccc22000000000052111000000000000c0000222500
00077770005555000007777000555500000000000000770000000007777000000000000000005500000000005555000000005000000000000000000000055000
00000000000000000000000000000000000111dddd0000000001100000000000000011dddd00000000000000000000000000000ccccc00000000000000000000
0000000000000000000000000000000000101d6666d00000000011dddd00000000101d6666d000000000011dddd00000000000c66667c0000000000000000000
000000000000000000000000000000000000d676666d000000001d6666d000000001d676666d0000000011d6666d0000000ddc6ccccc6c000000011dddd00000
000000000000000000000000000000000000d666666d00000000d676666d00000000d666666d000000010d676666d00000d66ccccc111100000011d6666ccc00
0000000000000000011d55500000000000cccdddd11005550000d666666d000000005ddd111ccc0000000d666666d0000d6761111155510000001d6766c766c0
000000000000000011d66665066600000c667cdddd15055500005ddd1110000000005dddd1c766c0000005dddd1100000d6666155555100000000d666c6ccc6c
00000055550060000d666661566c1100c6ccc6cdddd5005500005dddd1d5000000055ddddc6ccc6c000005ddddd150000d66611111115000000005dd1cccccc1
000dd55c111160000d666611d6c61510ccccc6155555555500005dccccc50000005555555c6cccc100005cccccdd50000d66ddd5666500000000055dd1cccc11
00d666c6c55510000d676ddddc7c15511cc1111ddd55555500000c66667c0550055505ddd1cccc110005c66667cd5000115dd566665000000000566551111151
0d611c7cc15551000d66dddd5c6c15511115551ddd5000000000c6ccccc6c550055505ddd1111151000c6ccccc6c000011055d66650000000000566661555551
0d116c6cc155510000ddddd5dc6cc15115555515555000000000ccccc11115500000005551555551000ccccc11110000010005dddd0000000000056666155510
0d666c6ccc555100000d55566c6cc15111555116666000000000111115551000000600666d155510000111115551000000000055555000000000005555511100
6d676c6ccc15515500005d666c6cc15101111155066600000000515555510000006660666d5111000000155555100000000000666dd55000000000666dd55000
66d666c6cc151555550055ddddc6c11005151550d06660600000551111100000006066660d5550500000011111000000000006666dd55000000066666dd55000
666dd55cc111000555555555505cc1000000550000066660000550066000000000000660d00555500000660055000000000666660dd50000000666600dd50000
00666000000000055555500000555000000000000000660000000006666000000000000000005500000000005555000006666000005555000666600000555500
111111111111111111111111333333333333333377777776b5000000000000b50003510000000000000ee0000000000000000000000000000000000000010000
115155555555551115dddd5133d553333533dd5376666665355000000000035500050000000000000eeaaee0000ee000000900000900909000111000001c1000
1555555dddd5d5511ddddd5113ddd331153dd51176666665035500000000355000055100060066000eeaaee00eeaaee0008aa800008aa80001ccc10001c7c100
1555d55dddd5dd511ddddd5115dddd511d5ddd517666666500355500003555000005000006000600303ee3030eeaaee000a77a9009a77a001c777c1001c7c100
15d5dd5ddddddd511ddddd511ddddd511dd5d551766666650035550000355500000500000677760035333353033ee33009a77a0000a77a9001ccc10001c7c100
15dddddddddddd5115dddd5115dddd5115dd5d5176666665111111101111111000155100076267005331313355331313008aa800008aa80000111000001c1000
15d5dd5ddddddd511555555115555551155555517666666513155551131555510050050007626600533333335533333300009000090900900000000000010000
15dddddd5ddddd511111111101111110011111106555555511111111111111110015510007666600055555500555555000000000000000000000000000000000
1ddddd5d5ddddd51111111113333333333333333000000000000000000000000077777000011108a002222005022220503000300300030000000888000000000
1d5ddddd5d5d5d5115dddd5135dddd51355d33530e82e8200b3440000eeeee2075666660011102005528825505288250bbbbbbb0bbbbbbb000081818a0008880
15d5dd5d55dddd511dddd5511dd11d5115dd5351e78888820bb004007262626c0065d560117110112258852222588522bb33bb33bb33bb330a08888880081818
15555d55555d5d511d5ddd511d15515115d5d551e8888882004008801525252000666660111111122718817227188172bbbbbbbbbbbbbbbb8008270780088888
15d5d55555d5555115dddd511d55555115dddd510888882008808ee802e5000000655d60111111122888888228888882bbbb0000bbbb00008008880080082707
155555551555555115dddd5115d5d55115dd5551008882008ee88e885e200000006666601111111228881882288188823bbbbbbb3bbbbbbb8808888088088220
1155551515555511155555511555555115555551000820008e880880252000000067777702111120028888299288882003333333333333300880888888808888
01111111111111101111111101111110011111100000000008800000000000000055555000222200992222900922229900300000000003000088888008888880
111111111111111133333333333333333333333333333333333333333333333300d7cd00cc331ccccccc11cc765dd76577777777777777657777777777777776
1155555555555511313335ddddddd55335dddd3dddddd53333555551313331530d77ccd0cc3111cccc313ccc765dd76566666666766667657666666666666665
15dddddd55ddd55115533ddddddddd511ddddd5ddddddd3113dddd5535353551d777cccdb3c111ccc3b333cc765dd76555555555765557657600000000333065
1d5ddddd5ddddd511dd35ddddddddd511ddddd5ddddddd5115ddddd55d353d517777cccc3cc131ccc33333cc765dd765dddddddd765dd765760b3bb3b3bbb365
1dd5dd555ddddd511d55dddddddddd511ddddd5ddddddd511dddddd5dd3d5d51dcccddddccc31c11c33333cc765dd765dddddddd765dd7657600000003bbb365
1dd5d5dd5ddddd511555dddddddddd5115555555d51155501ddddd5ddd5ddd510dccddd0cc331cc1cc333ccc765dd76577777777765dd765760bb3bbb3bbb365
1ddd5dddd5dddd5115555ddddddddd511dd155555d15dd511ddddd55dddddd5100dcdd00cc333ccccccccccc765dd76566666666765dd7657600000003bbb365
1ddd5dddd51555101dddd5ddddddd5511dd55ddddd5d5d5115ddd5d5dd5ddd51000dd000cc133ccccccccccc765dd76555555555765dd765760b3b3bb3bbb365
15ddd555515ddd511dddddddddd55d511d555555555ddd511d5d55dd5ddddd5156666666c1c1cccccc1ccc1c7777777777777765765dd7657600000000333065
1ddd5ddd55dddd511ddddddddd55dd51155d5d555ddddd511dd51155555dd55165511551c1c1cccccc1ccc1c7666666666666765765dd7657666666666666665
15d5ddddd5555551011d5d5dd5dd5d5115d5ddd5d5d5dd51015555d5ddd5555165155551cc1c1cccc1ccc1cc7655555555555765765dd7657675757575757565
15555d5d5d5ddd511551d5d515ddd551015d5d5d15155551155d5d5d5ddd555151155551ccc1c1cc1ccc1ccc765dddddddddd765765dd7657667575757575665
15d5d5d5555dd5511555551155d5d5511555d5d15555555115d555d5d5d5555165511511cccc1111ccc1c11c765dddddddddd765765dd7657675757575757565
1555555d55555551151555555d5d5551115555555dd5d551155555555555515165555151cc11ccc1111cc11c7777777777777765777777657667575757575665
115551555115551111511555555555111111555555555511115151115555511165555151c111cccccccccc1c6666666666666665766666657666666666666665
011111111111111001111111111111100111111111111110011111111111111051111115c1cccccccccccccc5555555555555555655555556555555555555555
c33bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb33cc33bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb33ccccccccccccccccc77776ccccccccccc
33b3b3b333bbbbbbb33333b33bbb33b3bb33bb33333b3b3333b3b3b333bbbbbbb33333b33bbb33b3bb33bb33333b3b33ccccccccccccccc7777776cccccccccc
533533353333333333553333533353353355335553335335533533353333333333553333533353353355335553335335ccccccccccc77777777776cccccccccc
555555555555555555555555555555555555555555555555555555555555555555555555555555555555555555555555cccccccccc777777777776cccccccccc
c5555555555555555555555555555555555555555555555cc5555555555555555555555555555555555555555555555ccccccc77777777777777667777776ccc
c5545554445544555544554445554554554455444555455cc5545554544444555544444445444454554444454555455cccccc77777777776766666677777766c
c5544445454445444454444454444544445444445444555ccc55554545455555555444445544444555555454545555ccccccc77777777777676666677777766c
c5544444444444444444444444444444444444444445455cccc555555555cc55555555555555555555cc555555555ccccccccc77777777777776666767676666
c5545444444444444445555544444444445555554444555c66666666666666666666666666666666c550505c0000000000000000ccccccc777cccccccccccccc
c5544444444444444445555544444444445444454445455c67777777777777756777777777777775c550505c0009999999999000cccccc77776ccc776ccccccc
c5544445444444444445555555555544445444455444555c67dddddddddddd5567dddddddddddd55c6d5d5dc009aaaaaaaaaa900c777c7777776c77776cccccc
c5544444444444444445555555555544445555554445455c67dddddddddddd5567d1111711771d55c6dddddc09a7777777777a90777777777776777776cccccc
c5544444444444444444444455555544444444444444555c67dd55555555dd5567d1117117711d55c6d5d5dc009aaaaaaaaaa900777777777767777776cccccc
c5544444444444445555544444444444455554444445455c67dd5dddddd6dd5567d1171177111d55c6d5d5dc000999999999900067777777666777776ccccccc
c5544444444444445555544444445555454454444444555c67dd5d5555d6dd5567dddddddddddd55c6d5d5dc0000000000000000c777777777767776c666cccc
c5544444444444444444444444445555455554444445455c67dd5d5555d6dd5567dddddddddddd55c6dddddc0000000000000000cc7c7c7777777777777766cc
c5544444444444444444444444444444444444444444555c67dd5d5555d6dd5567d6565656565d55c6d5d5dc0000000002222000002222000000000000000000
c5555554444444444444455545555554455555544445455c67dd5dddddd6dd5567d6565656565d55c6d5d5dc8880000022222200022222200000220000000220
c5555554445444445554444445555554454444544444555c67dd5d5555d6dd5567dddddddddddd55c6d5d5dc8888800022222220022222220020222000000220
c5555554444444455554444445555554454444544555555c67dd5d5555d6dd5567dda984a984dd55c6dddddc8888880022222220222882220020222000200000
c5544444444444444444444444444444455555554544455c67dd5d5555d6dd5567dda984a984dd55c6d5d5dc9998880088822220222888220000222000000000
c5544555444444444455555444455544444544454544455c67dd5dddddd6dd5567dddddddddddd55c6d5d5dc9999880088882220282288220000000000000000
c5544555454445444455555444444444444555554555555c67dd5d5555d6dd556755555555555555c6d5d5dc9999880088882220222222222000020000000000
c5544444444444444444444444444444444444444445455c67dd5d5555d6dd557555555555555555c6dddddc9999880088822200222022202000000000000000
c5545444444544444445444444445444444444444444555c67dd5d5555d6dd55d666666ddd5555dd6776d7769998800028222000222000000000000000000000
c5544444444444544444444445444444444444444445455c67dd5dddddd6dd5565dddd56d566665d766756659998000088220000822200000220000000000000
c5544445445444445444445444444544444444445444555c67dd5dd65dd6dd556666666656666665766756659980000082220000222200000220000000200000
c5545544444444444444444444444444444444444455455c67dd56666666dd5565dddd5656666665766756658880000022220000222200000000000000000000
c5544444444444444444444444444444444444444444555c67dddddddddddd556666666656666665766756658800000022200000222000000000000000000000
c5545454544444555544444445444454554444454545455c67dddddddddddd5565dddd565d6666d5766756650000000000000000000000000000000000000000
cc55454545455555555444445544444555555454545455cc6755555555555555d666666dd5dddd5d766756650000000000000000000000000000000000000000
ccc555555555cc55555555555555555555cc555555555ccc755555555555555555555555dd5555dd655215560000000000000000000000000000000000000000
cc777777777777cccc777777777777cccc777777777777ccccccccccccccc9cc0000000028882220000000028822000000000088200280000000200000288220
c76777776655665cc76777776655665cc76777776655665ccccccccccccc9a9c0020000289999998000000289888999800000889228899980002200028899998
c76700076650065cc76770006655005cc76777000655605cccccccccccccc9cc0000088899979779000088888999977900000088889977790000000889997779
c76700000000065cc76770000000005cc76777000000005cccccc9cccceccbcc0020088999997777000088999999777700028888899977770002222899997777
c76700076650065cc76770006655005cc76777000655605ccc9c9a9cceaec3cc0220028999997779020089988999777900089988899797790022888999999779
c76777776655665cc76777776655665cc76777776655665cc9a9c9ccccecc3cc0000029988999998000028828899999800028882899999980000028999989998
cc777776655555cccc777776655555cccc777776655555cccc9ccbccccbcc3cc0000028882889820000002222899820000000022299888000000002899888820
cccccc0000cccccccccccc0000cccccccccccc0000ccccccccbcc3cccc3cc3cc0000002820022200000002200000000000002000228000000000000288200000
ccc7767666665cccccc7767666665cccccc7767666665ccc00bb00003000300030003000cccccccccccccccccc2222222cccccccccccc222222ccccccccccccc
cc766666666665cccc766666666665cccc766666666665cc0b342000bbbbbbb0bb33bb33cccccccccccccccccc2d555552ccccccccccc222d522cccccccccccc
c555777777777755c555577777777755c55555777777775508828800bb33bb33bbbbbbbbcccccccccccccccccc255555521111111111122255522ccccccccccc
5655576767676755566555676767675556665557676767558ee88880bbbbbbbbbbbbbbbbcccccccccc222222222555555211111111111222555222222ccccccc
5655566666666655566555666666665556665556666666558e888880bbbb0000bbbbb3bbcccccccc225555555522555555211111221112222552222552cccccc
5655566666666555566555666666655556665556666665558888ee803bbbb0003bbbbbbbccccccc255dddd5555552555552211222222212225522255552ccccc
0600055555555000066000555555500006660005555550008eeeee803bbbbbbb03333330ccccccc2252525555d555552222222225555552222252555552ccccc
c000cccccccc000cc0000cccccc0000cc00000cccc00000c088888000333333000300300cccccc222222525555dd55552222222222555522222255555522cccc
000000000000000000000000000022222222000000022222222000000000000000000000ccccc222222225255555d55522221111111111111225255552222ccc
1100000000c1100000000000002244444444220002244444444220000002222222220000cc222555555522525555555552213b3bbb733333312255552222222c
011d55500c61510000000000002444444449420002444400149120000224444444442200c255555555555555555555d222213333bbb73333312d222555555552
00d66665c7c155100000000002244444444444202244444001414200024444444449420025dddddddddd5d55555555211122133333bb73333122111255555552
0d666661c6c1551000000000022444411144412022444444421442002244444444444420255555555555555555555520012221111333b7331222001225252525
0d666611c6cc15100000000002244440011401202244444424114100224444444444442052252525252525555555252111222222211111112222111252522225
0d676ddddc6cc1510000000001224444001401201224442244442000224444400144412051122222222222222222222222222222222222222222222222222220
0d66dddd5c6cc15100000000012222244441242011222224444420001224444400140120c5112121212122222221212121212222222222222222212121212120
00ddddd5d5c6c1100000000000112224422122100112111299a090001222224444412420cc50111212121212121212121212122222222222221212121212120c
000dd55dd50cc10000440000000111122411200000111011100000000112222422112210cccc00111111112121211111111121212222222121212111111020cc
00005ddddd50000000949900000011124444200000110011000000000011111244442100cccccc00000101121211111111111212121212121212011111120ccc
000555ddd555000009a9aa900000111499a0900000110011000000000000101499a09000ccccccccc0111111111201111111112121212121212011111220cccc
0005505666665000499a9a9400011200110000000122001200000000000010199a999000cccccccccc00111111200000001111111111111200011111000ccccc
005550000666500049994a94000114400140000001144012400000000000112244442000cccccccccccc0000000ccccccc01111111111220ccc00000cccccccc
005500006665550049994994000002490119000000024901290000000000111122220000ccccccccccccccccccccccccccc001111111200ccccccccccccccccc
555500006666555502424420000000229a9000000000249a900000000000000000000000ccccccccccccccccccccccccccccc00000000ccccccccccccccccccc
__label__
444444444444444444444444444444444444444444444444555ccccccccccc331ccccccc11cccccccccccccccccccccccccccccccccccccccccccccccccccccc
444444444444444444444444444455555544444444444445455ccccccccccc3111cccc313ccccccccccccccccccccccccccccccccccccccccccccccccccccccc
444555555444444445444444444455555544444444445444555cccccccccb3c111ccc3b333cccccccccccccccccccccccccccccccccccccccccccccccccccccc
444555555444445444444444444455555544444444444445455ccccccccc3cc131ccc33333cccccccccccccccccccccccccccccccccccccccccccccccccccccc
444555555444444444444444444444444444444444444444555cccccccccccc31c11c33333cccccccccccccccccccccccccccccccccccccccccccccccccccccc
444444444444444444444444444444555444444444444445455ccccccccccc331cc1cc333ccccccccccccccccccccccccccccccccccccccccccccccccccccccc
444444455554544454444444444444444444444444444444555ccccccccccc333ccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc
444444455554444444444444444444444444444444444445455ccccccccccc133ccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc
444444444444444444444444444444445444444544444444555ccccccccccc331ccccccccccccccccccccccccccccccccccccccccccc77776ccccccccccccccc
444445444444444444444444445445444444444444444445455ccccccccccc3111ccccccccccccccccccccccccccccccccccccccccc7777776cccccccccccccc
444444444544544444544454444444444544544444545444555cccccccccb3c111ccccccccccccccccccccccccccccccccccccc77777777776cccccccccccccc
444444444444444444444444444444444444444444444455455ccccccccc3cc131cccccccccccccccccccccccccccccccccccc777777777776cccccccccccccc
444444444444444444444444444444444444444444444444555cccccccccccc31c11cccccccccccccccccccccccccccccc77777777777777667777776ccccccc
444445444454554444440000000005444454000000444540000000000cc0000000000000000ccc0000000cccc0000000000000000000066666677777766ccccc
444455444445555444009aaaaaa9900444009aaaa900540aaaaaaaa990c0aaaaaaaaaaaaa90c009aaaaa900c00aaaaa900aaaaaaaaa9900666677777766ccccc
4444555555555555509aaaaaaaaaa900509aaaaaaaa9050aaaaaaaaaaa00aaaaaaaaaaaaa9009aaaaaaaaa9001aaaaaa01aaaaaaaaaaaa90666767676666cccc
44444444555ccccc09aaaaaaaaaaaa100aaaaaaaaaaa100aaaaaaaaaaa90aaaaaaaaaaaaaa00aaaaaaaaaaa901aaaaaa01aaaaaaaaaaaaa90ccccccccccccccc
44444445455ccccc0aaaaaaaaaaaaa109aaaaaaaaaaa919aaaaaaaaaaaa1aaaaaaaaaaaaaa09aaaaaaaaaaaa01aaaaaa919aaaaaaaaaaaaa0ccccccccccccccc
44445444555cccc09aaaaaaaaaaaaa11aaaaaaaaaaaa919aaaaaaaaaaaa1aaaaaaaaaaaaaa19aaaaaaaaaaaa019aaaaa911aaaaaaaaaaaaa90cccccccccccccc
44454445455cccc0aaaaaaa11aaaaa19aaaaa91aaaaa919aaaaa19aaaaa1aaaaaaaaaaaaaa1aaaaaa11aaaaa919aaaaaa11aaaaaaaaaaaaaa0cccccccccccccc
44444444555ccc09aaaaaa1115555529aaaaa11aaaaa91aaaaaa11aaaaa15555aaaaaa55551aaaaaa11aaaaa911aaaaaa119aaaaa119aaaaa0cccccccccccccc
44444445455ccc0aaaaaa9110055525aaaaaa19aaaaa11aaaaaa19aaaa915555aaaaaa22521aaaaaa91aaaaaa11aaaaaa919aaaaa111aaaaa90ccccccccccccc
45444444555ccc0aaaaaa1110000000aaaaaaaaaaaaa11aaaaaaaaaaaa910000aaaaaa000019aaaaaaaaaaaaa01aaaaaa911aaaaa011aaaaaa0ccccccccccccc
44444445455cc09aaaaaa1100000009aaaaaaaaaaaaa11aaaaaaaaaaaa110cc0aaaaaa90cc09aaaaaaaaaaaaa019aaaaaa11aaaaaa119aaaaa0ccccccccccccc
44444444555cc09aaaaaa91aaaaa009aaaaaaaaaaaa919aaaaaaaaaaa910ccc0aaaaaa90cc09aaaaaaaaaaaaa019aaaaaa11aaaaaa111aaaaa90cccccccccccc
55544445455cc0aaaaaaaaaaaaaa10aaaaaaaaaaaaa919aaaaaaaaaa9220ccc0aaaaaa90cc01aaaaaaaaaaaaa911aaaaaa919aaaaa011aaaaaa0cccccccccccc
44545444555cc0aaaaaaaaaaaaa911aaaaaaaaaaaaa11aaaaaaaa995520cccc0aaaaaa90cc01aaaaaaaaaaaaa911aaaaaa919aaaaa0119aaaaa0cccccccccccc
44544445455cc0aaaaaaaaaaaaa119aaaaaaaaaaaaa11aaaaaa1555550ccccc0aaaaaaa0cc01aaaaaaaaaaaaaa11aaaaaaa11aaaaaa111aaaaa90ccccccccccc
55554444555cc09aaaaaaaaaa9211aaaaaa11aaaaaa11aaaaaa125500cccccc0aaaaaaa0cc01aaaaaa11aaaaaa11aaaaaaa11aaaaaa011aaaaaa0ccccccccccc
44454445455cc0599aaaaa9952220aaaaaa11aaaaa910aaaaaa1100cccccccc0aaaaaaa0cc019aaaaa11aaaaaa11aaaaaaa11aaaaaa011aaaaaa0c0000cccccc
55554444555ccc05dddddddd552005ddddd21dddddd10dddddd200ccccccccc0ddddddd0cc02dddddd01dddddd02dddddd015ddddd0015ddddd500d7cd0ccccc
44444445455000005dddddddd00000ddddd505ddddd505ddddd500ccccc00000ddddddd0cc05ddddd500ddddd505ddddd002ddddd0002ddddd500d77ccd0cccc
444444445509aaaaaaaaaaaa99000000000099aaaaaaaaaaaaaaa0ccc0099aaaaaa99000c00aaaaaaaaaaaaaaaaaa000000000009aaaaaaaa9900077cccd0ccc
44444445450aaaaaaaaaaaaaaaa90cccc09aaaaaaaaaaaaaaaaaa10c09aaaaaaaaaaaa90001aaaaaaaaaaaaaaaaaa0ccccccc09aaaaaaaaaaaaa9007cccc0ccc
44445444550aaaaaaaaaaaaaaaaa90cc09aaaaaaaaaaaaaaaaaaa100aaaaaaaaaaaaaaaa001aaaaaaaaaaaaaaaaaa90ccccc09aaaaaaaaaaaaaaaa00dddd0ccc
44454445409aaaaaaaaaaaaaaaaaa00c0aaaaaaaaaaaaaaaaaaa9109aaaaaaaaaaaaaaaa9019aaaaaaaaaaaaaaaaaa0cccc00aaaaaaaaaaaaaaaaaa00dd0cccc
4444444450aaaaaaaaaaaaaaaaaaa9000aaaaaaaaaaaaaaaaaaa910aaaaaaaaaaaaaaaaaa019aaaaaaaaaaaaaaaaaa0cccc09aaaaaaaaaaaaaaaaaa90d0ccccc
4444444540aaaaaaaaaaaaaaaaaaa9109aaaaaaaaaaaaaaaaaaa110aaaaaaaaaaaaaaaaaa011aaaaaaaaaaaaaaaaaa90cc019aaaaaaaaaaaaaaaaaaa00cccccc
4544444409aaaaaaaaaaaaaaaaaaa9109aaaaaaaaaaaaaaaaaaa119aaaaaaaaaaaaaaaaaa911aaaaaaaaaaaaaaaaaaa0cc019aaaaaaaaaaaaaaaaaaaa0cccccc
444444450aaaaaaaaaaaaaaaaaaaa911aaaaaaaaaaaaaaaaaaaa109aaaaaaaa11aaaaaaaa911aaaaaaaaaaaaaaaaaaa0c0119aaaaaaaaaaaaaaaaaaaa0cccccc
555544440aaaaaaaa11aaaaaaaaaa111aaaaaaaaaa111115555510aaaaaaaa1111aaaaaaaa0155555aaaaaaaa5555550c0111aaaaaaaaa91aaaaaaaaa90bbbbb
444544409aaaaaaaa111aaaaaaaaa111aaaaaaaaaaaaaaa2555520aaaaaaaa1111aaaaaaaa0255552aaaaaaaa555252000111aaaaaaaaa111aaaaaaaaa03333b
44455440aaaaaaaa9111aaaaaaaaa119aaaaaaaaaaaaaa91255550aaaaaaaa1001aaaaaaaa0252551aaaaaaaa951aaaaaaa119aaaaaaaa1119aaaaaaaa035333
55554440aaaaaaaa1111aaaaaaaa9119aaaaaaaaaaaaaa91000000aaaaaaaaaaaaaaaaaaaa0000011aaaaaaaa901aaaaaaa119aaaaaaaa0111aaaaaaaa905555
44444409aaaaaaaa1119aaaaaaaa911aaaaaaaaaaaaaaa110ccc00aaaaaaaaaaaaaaaaaaaa00cc011aaaaaaaaa019aaaaaa911aaaaaaaa9011aaaaaaaaa05555
5444440aaaaaaaaa1109aaaaaaaa110aaaaaaaaaaaaaaa110ccc09aaaaaaaaaaaaaaaaaaaa90cc011aaaaaaaaa119aaaaaa911aaaaaaaaa011aaaaaaaaa04555
5444440aaaaaaaa9110aaaaaaaaa110aaaaaaaaaa1111111000009aaaaaaaaaaaaaaaaaaaa90ccc019aaaaaaaa111aaaaaaa119aaaaaaaaa19aaaaaaaaa90455
5444409aaaaaaaa1110aaaaaaaa9119aaaaaaaaaaaaaaaaaaaa009aaaaaaaaaaaaaaaaaaaa90ccc019aaaaaaaa911aaaaaaa119aaaaaaaaaaaaaaaaaaaaa0555
444440aaaaaaaaa1119aaaaaaaa9119aaaaaaaaaaaaaaaaaaaa109aaaaaaaaaaaaaaaaaaaa90ccc011aaaaaaaa9115555552111aaaaaaaaaaaaaaaaaaaaa0ccc
444440aaaaaaaa91109aaaaaaaa110aaaaaaaaaaaaaaaaaaaaa10aaaaaaaaaaaaaaaaaaaaaa0ccc011aaaaaaaaa125555550111aaaaaaaaaaaaaaaaaaaaa90cc
444409aaaaaaaa1110aaaaaaaaa110aaaaaaaaaaaaaaaaaaaaa10aaaaaaaaaaaaaaaaaaaaaa0ccc011aaaaaaaaa0555555001119aaaaaaaaaaaaaaaaaaaa90cc
44440aaaaaaaaa1110aaaaaaaa91109aaaaaaaaaaaaaaaaaaa910aaaaaaaaaaaaaaaaaaaaaa0ccc011aaaaaaaaa0000000000111aaaaaaaaaaaaaaaaaaaa90cc
44440aaaaaaaa91109aaaa000000000000aaaaaaaaaaaaaaaa910aaaaaaaaa5555aaaaaaaaa0ccc011aaaaaaaaa90cccc00000019aaaaaaaaaaaaaaaaaaa0ccc
44409aaaaaaaa1110aaaa07777777777770aaaaaaaaaaaaaaa110aaaaaaaaa5555aaaaaaaaa0ccc011aaaaaaaaaa0ccc0dddd1101aaaaaaaaaaaaaaaaaa90ccc
4440aaaaaaaaa1110aaa0767777766556650aaaaaaaaaaaaaa110aaaaaaaaa5555aaaaaaaaa0cccc01aaaaaaaaaa0cc0d6666d11029aaaaaaaaaaaaaaa90cccc
4440aaaaaaaaa1110aa907677700065560509aaaaaaaaaaaaa100aaaaaaaaa0000aaaaaaaaa0cccc019aaaaaaaaa0c0d666676d1012299aaaaaaaaa99d50cccc
44402dddddddd2100dd507677700000000505ddddddddddddd100ddddddddd0cc0ddddddddd0cccc01ddddddddd50c0d666666d10122555dddddddddd50ccccc
444402dddddddd10c055076777000655605025dddddddddddd5005dddddddd0cc0dddddddd50cccc05ddddddddd0cc0566666650112525dddddddddd20cccccc
4444502ddddddd20cc020767777766556650255dddddddddddd0c0dddddddd0cc0dddddddd0ccccc0ddddddddd0ccc00111ddd5000025ddddddddd500ccccccc
4444440000000000ccc000777776655555000000000000000000c0000000000cc0000000000ccccc0000000000cccc05d1ddd5d5ccc000000000000ccccccccc
44444444555ccccccccccc00000000000077777777777777667777776ccccccccccccccccccccccccccccccccccccc055ddd5ddc766c0ccccccccccccccccccc
44444445455ccccccccccc0776766666507777777776766600000000006ccc0000000000000000000cccccccccc00000d555dd16ccc60ccccccccccccccccccc
44444444555cccccccccc07666666666650077777777676606600666600ccc0666600660660066660cccccccccc05505dddddd16cccc0ccccccccccccccccccc
44444445455ccccccccc0555557777777755077777777776066006606606cc0066000660660066000cccccccccc055555dddd15111cc0ccccccccccccccccccc
44444444555cccccccc056665557676767550ccccccccccc07600760660cccc0760c076666007660ccccccccccc055550555515555110ccccccccccccccccccc
44444445455cccccccc056665556666666550ccccccccccc07700770760cccc0770c0770760077000ccccccccc77000005dd615555510ccccccccccccccccccc
44445444555cccccccc056665556666665550ccccccccccc07700770770cccc0770c0770770077770cccc777c777777055dd66155510cccccccccccccccccccc
44454445455cccccccc006660005555550000ccccccccccc00000000000cccc0000c0000000000000ccc77777777770055dd0661110ccccccccccccccccccccc
44444444555ccccccccc0000000000000000cccccccccccccccccccccccccccccccccccccccccccccccc7777777770555500666600cccccccccccccccccccccc
44400000000000000000000000000000000000000000000000000cccc0000cccc00000000000000000000000077760000000000000000000c000000000000ccc
4540e66777777766e06776e0e670ccccccc076e0e6677777766e0cccc0e670ccc06776e0e6677777766e0e67707770776e06776e006776e00e677777766e0ccc
44408888888888888088888088870ccccc0788808888888888880cccc088870cc08888808888888888880888870707888808888800888880e888888888880ccc
444088888888888880888880888860ccc06888808888888888880cccc0888860c088888088888888888808888860688888088888008888808888888888880ccc
45508888888888888088888088888e0c0e8888808888888888880cccc088888e008888808888888888880888888e888888088888008888808888888888880ccc
444088888888888880888880888888e0e88888808888888888880cccc0888888e088888088888888888808888888888888088888008888808888888888880ccc
4440000088888000008888808888888e888888808888800000000cccc08888888e88888088888000000000888888888880088888008888808888888000000ccc
44444440888880ccc0888880888888888888888088888e66e0ccccccc08888888888888088888e66e0cccc08888888880c08888800888880088888880ccccccc
55544440888880ccc088888088888888888888808888888880ccccccc0888888888888808888888880ccccc088888880cc08888800888880c0888888e0cccccc
55544440888880ccc088888088888888888888808888888880ccccccc0888888888888808888888880ccccc088888880cc08888800888880cc088888860ccccc
44444440888880ccc088888088888888888888808888888880ccccccc0888888888888808888888880cccc08888888880c08888800888880ccc088888860cccc
4444bbb0888880bbb088888088888888888888808888800000000cccc08888888888888088888000000000e888888888e0088888ee88888000000888888e0ccc
44443bb0888880bb30888880888880888088888088888ee6666e0cccc08888808888888088888ee6666e0e88888888888e08888888888880e666e88888880ccc
55445330888880335088888088888008008888808888888888880cccc08888800888888088888888888808888888888888088888888888808888888888880ccc
554455508888805550888880888880c0c08888808888888888880cccc0888880c088888088888888888808888880888888088888888888808888888888880ccc
554455508888805550888880888880ccc08888808888888888880cccc0888880cc0888808888888888880888880c088888008888888888008888888888880ccc
444445508888805540888880888880ccc08888808888888888880cccc0888880ccc08880888888888888088880ccc088880c0888888880c0888888888880cccc
555554400000004440000000000000ccc00000000000000000000cccc0000000cccc000000000000000000000ccccc00000cc00000000cc000000000000ccccc
555544444444444444444445455ccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc
444444444444444555554444555ccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc
555445555554444555554445455ccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc
555445555554444555555444555ccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc
555445555554444555554445455ccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc
444444444444444444444444555ccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc
554444455544555554444445455ccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc
444444444444555554444444555ccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc
444444444444444444444445455ccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc
444444455555444555554444555ccccccccccccccccccccccccccccccccccccddddcccccccccccccccccccccccccccccccccccccccccc33bbbbbbbbbbbbbbbbb
444444455555444555554445455cccccccccccccccccccccccccccccccccccdaa3adcccccccccccccccccccccccccccccccccccccccc33b3b3b3bb33bb33b333
444444455555444555555444555ccccccccccccccccccccccccccccccccccdaaaa3adccccccccccccccccccccccccccccccccccccccc53353335335533553355
444444455555444555554445455ccccccccccccccccccccccccccccccccccdaaaa3adccccccccccccccccccccccccccccccccccccccc55555555555555555555
444444444444444444444444555cccccccccccccccccccccccccccccccccc5aa66665cccccccccccccccccccccccccccccccccccccccc5555555555555555555
444455555444555554444445455cccccccccccccccccccccccccccccccccc5a67171ccccccccccccccccccccccccccccccccccccccccc5545554554455445544
444455555444555554444444555ccccccccccccccccccccccccccccccccccc5777775cccccccccccccccccccccccccccccccccccccccc5544445445444444454
444444444444444444444445455cccccccccccccccccccccccccccccccc2222577755cccccccccccccccccccccccccccccccccccccccc5544444444444444444
444444444444444444444444555ccccccccccccccccccccccccccccccc6222225552ccccccccccccc9ccccccc9ccccccccccccccccccc5545444444444444444
444444444444444444444445455ccccccccccccccccccccccccccccccc66cc2222225c55cccccccc9a9ccccc9a9cccccccccccccccccc5544444444444444444
444444444444555555445444555ccccccccccccccccccccccccccccccc666c2222255555ccccccccc9ccccccc9ccccccccccccccccccc5544445445444445554
444444444444555555444445455cccccc9cccccccccccccccccccccccc666c22222c5555c9cccceccbcccceccbccccccccccccccc9ccc5544444444444455554
444444444444555555444444555ccc9c9a9cccccccccccccccccccccccccceddd11ccc9c9a9cceaec3ccceaec3cccccccccccc9c9a9cc5544444444444444444
444444444444444444444445455cc9a9c9cccccccccccccccccccccccccccdddc111c9a9c9ccccecc3ccccecc3ccccccccccc9a9c9ccc5544444444444444455
444444444444444455554444555ccc9ccbcccccccccccccccccccccccccc888cc322cc9ccbccccbcc3ccccbcc3cccccccccccc9ccbccc5544444454445444455
444444444444444455554445455cccbcc3ccccccccccccccccccccccccc7777cc35555bcc3cccc3cc3cccc3cc3ccccccccccccbcc3ccc5544444444444444444
44444444444444444444bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb444444444445
444444444444444444443bbb33b333bbbbbbb33333b333bbbbbbbb33bb333bbb33b3bb33bb33bb33bb3333bbbbbb3bbb33b33bbb33b33bbb33b3444445554445
44445555554455555544533353353333333333553333333333333355335553335335335533553355335533333333533353355333533553335335555444444445
44445555554455555544555555555555555555555555555555555555555555555555555555555555555555555555555555555555555555555555555444444445
44445555554455555544555555555555555555555555555555555555555555555555555555555555555555555555555555555555555555555555444444444444
44444444444444444444455545544455445555445544445544555544554445554554554455445544554444554455455545544555455445554554445555545555
44444444555544445555544445444544454444544444454445444454444454444544445444444454444445444544544445445444454454444544445555545555
44444444555544445555444444444444444444444444444444444444444444444444444444444444444444444444444444444444444444444444444444444444
44444444444444455555444444444444444444444444444444444444444444444444444444444444444444444444444444444444444444444444444444444444
44444444444444455555444444444444444444444444444444444444444444444444444444444444444445555554444444444555555444444444444444444555
44444444444444455555444444444454444455555544445444444454444455555544444444444444444445555554444444444555555444444444444444444555
44454444444444455555444444444444444555555544444444454444444555555544444444444444444445555554444444444555555444444444444444444555
44444444444444444444444444444444444455555544444444444444444455555544444444444444444444444444444444444444444444444444444444444444
44444444444455555444444444444444444444444444444444444444444444444444444444444444444444455544444444444445554444444444444444444445
45444444444455555444444444444544454444445555454445444544454444445555444444444444444444444444444444444444444444444444444444444444
44444444444444444444444444444444444444445555444444444444444444445555444444444444444444444444444444444444444444444444444444444444
__gff__
0000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000001010101010100000000000000000000010101010100000000000000000000000101010101010101008080010101010101010101010101010180800101010101
0101010101010101010101018080808001010101010101010101800101808080010101010101010101018000000000000101010101010101010101000000000000000000000080800000000000000000000000000000000000000000000000000000800000000000000000000000000000000000000000000000000000000000
__map__
000101877f402f111009402f0b150640105f0b0548296f442c6d0103482c57442f55010340565a050340535b0306405c4c0e084024780f0601007809090100530422011a730a0201176d09020108640f0b53157b01247008080d097e1b03011c7a05010f176601040f126f01030f116f01020f166f01020f056f01030f086f01
0210066f0201101866020110176f020110207502010f1d750102012c73120501176204040109780702010b75050301247b03030133780b06012a7803034a1c7d4a207d4a317c4a317a4a2e7a4a2e7c4a2b7c4a287c4a0b7d4a0f7d4c1e794a1b724a1e7210307802010f2d7801020120650303012762030201205f02024f266f
53196c4f0d744a28614a21644f1d6c01215a06014a185b4a165b4a0d4e4f225901305809034f1e474f0e54013c5e0702013c6424090147610303014d5e060301525b010301525705040157590401015b59020501575d040401565d0101016060021101625c080d016a381f310d44451c05014658060201465102070143560304
44435e01064749570163510704015c5407010160420a0a0f194f01040f174f01030f204f01030f214f01020f415101030f3c500102103f51020110244f0201104e5102010f4d5101020f695501030f66550102106055020101165503024944554f66504a684f4a664f4a644f4a545c4a545e4c595b4a53554a55554a645a4a66
5a4a685a4a3d624c3f624a41624f3e634f5363514f5d51675b5154564f5a584f5a6351415d011456020303104b0506010b5505020104580417010c4f0201010e430301015e3e03010f044801040f06480102100c570201012a5b120f012d700803012a6a050301386a0403011c5402010122550201012a580503012e50070502
1b480d07011056030301164402014413590103471754493a364a05574a05514a04434a074301247e6503018574040a45395a030146486044566101034759630d144b080451164a51224701105c0b0301085c08084a15624a13624a1162452b410301011f3d0c05013f30050144333f0103013e370610014437070301343f0102
013a3e0403012e3a05070141250607462d4446304453243c012e2c05090125300301011a2f0503452b33030101232c020501173a020501183f070247262f441e3d01024718364a1c3e4a1a3e4a3b3d01333d02024c37324a344b01643b06074a3039011e2b050101162503020136330306010d2804040100220d0a0123281e04
011d22030101262106020132200201013a220706010d22030201001a0a08013111130301151a030501181e03014f25474a402f4a422f513c364f403651453653553e0147290408014b2f1a0401513f060101473e0503444b330107015938050701512b0601014d24020101592402010160250602015f2c0f0301662503070147
1f0201014f1c0702014b180201014415030501420b0203013a0e05030100002f1a012f00150b012f170d03013f1405064a3c0d4a304b4a370f4a340f4a384b4a310f4a38164a35164a3216015b190505016000291e016d28040101712f180901801e091101752b0301017c2804030175250301016e220301017d220301016534
04010162330302016d32040246483d012f240201012b34030101172f03044c0f424c191d513427512a205165245155444f4c444f612b4f582e4f4e2e4f43244f531b4f122b4c5d184a5f3d4a66324a6f364a7e204a6f204a76234a6f264a76294a7e264a7e2d4a642a4a64284a45144a511a4a531a4a0b204a0d204a0d1e4a0b
1e4a17234a1e2053542a0f3d390103103a39020110403102010f4231010210453a020110633502010f613301030f5f3301020f2d3501020f2e350103102b2c0201100d1a02010f0c1a01020f0a1a01040f221a01050f241a01030f1f1a01020f3b1a01020f391a01030f441a010410361a020110531e020110681e02010f631e
01030f621e01020f671e01020f372c01020f352c01040f342c0103107d23020101393705020110510605010e4f050203003f0314060244070401043d020201003d040301002c171101104d010101124e020101274d170301264a0603012b450902063445070301244c0202013e4922080130470802013e470b02012749010101
344601010153470702015d4803010156460201010252050101127c0705014471030201447a0301013e77030201687a0601016b74060301627a0304015a74080a0162740401017171050d016769040501716e020201736e03030186690308446a7701034571700201456f77020147687d476473476d7d0176720301017d750301
0176780406017a7b0b0301837802034a636a4a656a4a656c4a636c4c5b374c7e744a77744a77764a6f794a6f7c515e73015777030201517a03014f4d7d4f437d513a724f5179516d734c63794a52794f567d4a45794a45704a3f764a587601173704034b2e6f4b31574b37324b1d2e4b653a000170111001007e150301006615
0b010f740603010074020a01077a030144107b0103010f78010301117804030112770301450f770301470f65471073550d7c0f057101020f07710103100871020100016e1c1201007e140301006f0402011b6f040c0100740a0701147b0b060100661f09010d7803024e177a43027101034c077d4c0e7d0f126f01040f1a7601
030f187601020f0c6f0102100e6f020110056f020110037b020101146f07071015760201000101fe7f429f4511074203630805051f5a0405031f4509164248420a0813355e0801133e5a0a011328670d01133f770901133170080113147d2d01042d710403061076040b0541780709054367050d0cb851010605c867371a09f4
640c0509e7610d0a08f95907070cfa6001040af65d03010aeb5b06010aeb4f0b0109de5e090d09cd61110a0bef5602050adf570d0108f949070d0bfe56020342f956050354e86054d76052e15d0be55002070aef550a0108c057092a09d058030609c95e040d0acd5a030109db54040409e24905030ad251030109cb4e070409
c54b06090ada47030154f34e09a56503020b9c620203099a5f05020b9f69030308a84a081d099669080309866c2f150a8b6209010a99650501438e5f020309905f04020b8b5d0304097a61080c09826904184590610401449e610103469a68469a64087e39211f09b5690b180cb16701050ca66701050c936601060c8a660106
0ab06603010ab6630a010bbe6102020ab05d0e010bb05b02020cb86401050cb85e01050ab2570e010cb858010509bd5406030ab0500d010ca45801040abd4b030108b0393f090bc14e03060bc04b02090bc34b020944c248010348c54a0bc14203060bc04202060bc34202060ab04c03010ab74903010ab046030154b44f54ad
6b54906b52be6852b96852c74a0bef39021043f64f030109e54c060408f1390f100ad148030143ec57030149e9560ae25103010aec46030152d3560cf24901060cd24201060cdb4201050cb84a010652b8560aa35c05010af159030142c354060354ce4d52b65c52b7620ad057060143bd50030143b057020143be5d020152b4
5652ba5c43815d0104087e58100543945f06010c9c6601030a89650d014396650301529364528d6443d25e0103095b74270d0800680b084afa584afc584af75c4af2584adb464ad2474ae45b4ae05b4ace594ac4564ac6564ced454ae34f4ae34d4ae3534ae3554ab1444ab14a4ab8474aa65a4aa45a4ca6644ab1644a97684a
a0680a715e03010a665b0501436b58010709675f0506095d580904086a4d070b0a765a03010971560302097b5603020a755205010863401b0d0c774d01050c725801060c775301070a736407010a60620301095565060309555508090948580d290a606803010c615c01060c616901050a606e03010c616f01050c6163010509
727105030a786e02010a686b0e010b6c6402070a6e67030109557106100c696c0108546b73546073546057437a7101030b7a6d02034c7d6f4a80724a80700a7a7005014a616d4a61674a61614a72554a7c554a78504a76500c746501060c746c01054a77594a725d09776103034a6a694a6a674a566f4a566d4a56634a566152
587051596454585452706a0a675403014a68530a615005014c644f0b614b0205080077100a08523911120a505103014a51500b484a030b0c495501030c515201060a554e08010c564f01060c5b4f01064a574d4a5a4d0a4b4e03014a4c4d053d5b0b070d137e2f03053f67050708446004030b465d020305315f0d03041f5e09
0e090d7408030b1077020308107d010208107f030208107a01010722740301072b77030107257a04010a00700e010a126d03010a0b6a03010c136e0106440c7101030c077101030c02710103051a640608032d68040906306805020d276807040630710f0307356d0201053b6b0503073865040108466802050b446a02020847
72010308457b030608477901010b437f020208447c01020a1a7603010c1b770107073a7b0201053e780502433c6e01030727700301072e6402010627610402073858020106274f080c062e5606050a12670c010c136801050900740c03480f7308196803030b17680202081c68010154365e54425a43325b010454387d542a7d
541c7d514577512b67524f575041665233705116664f4566527f734f31675031554a30524a3054082a5903030b2d580202082b580201082d5a01011029630201103e6202010f3d6201030f356201020f326a01020f426e01040f416e01020f457401020f397401020f377401050f367401040f31740102103b74020110296c02
010f2b6c01030f2c6c01020f256c01020f1c6c01060f226c01030f216c01050f1e6c01020f1b6c0104103f7a0201101f6c0201131a6305014a2c764c286f4a23734a1b754a0c6f4a0c69082f6d0203082e6b0202082e6e0101431156020344115a01030a1259080109085d0e06090f55020409134c0404051c5d040209166003
0247145c0a0d580201080050020a08004905070a065305014502590201460852051c4f04080a12550d01081a5204030b1e5302020b11490209090043140608223007190b294402060829300514082b4401020b203d0203084539030e0821400101081e3d0202081d30050d08234904020a1c4904010821460101540e42540642
49063e4c064c07355203014a36504a1d4d4a1d4b0a0f4f02014a20424a1d5c101d5702010f1e5f01020c136301040c155001050c155601030a144603010c15470105073d5003014a3e4e09454e03034a2c4e4a2a4e43055701030806560203090257030208005a08090b085a02030a054d03010b065402024a0f4d4a0f4b4c46
4d0a053f030108003b02080b083b02050800300b0b080b30020a084b4707040848390a094a4c454a4e454a5045514f4641225b06034a245d4a265d0b0966020208006303054a06664a04664a04644a0664089f4c090c08a839080e089f39090c0aa24803014aa64a4aa34a4aa04a4ca3470f336201034c46664a29604bc04a4b
7f604b49574b063e4aa6464aa0464abe534ab15a4abe604ae3474ae5474a50434a4e434a4c434a20444a15454a1d484a154b4a15494a46764a44764a157a4a157c4a806e4af6544af3544af0544a83674a836500ec70131009fe74030d08fe6003110de97e150308ea60032145f060040156f16e000000000000000000000000
__sfx__
010c00000f51014510185101b510205102451011510165101a5101d510225102651013510185101c5101f5102451028510285102851028510285102851028515240042450225504255052650426502265050e500
010c000014730187301b730207302473027730167301a7301d730227302673029730187301c7301f73024730287302b730307403073030730307303072030715247042470225704257052670426702267050e700
010a000024045270352d02523045260352c02522045250352b02522035250352b02522035250252b01522725257252b71522715257152b71522715257152b7151700017000170001700017000130000c00000000
010a000021705247052a7052072523715297151f72522715287151f71522715287151f71522715287151f71522715287151f71522715287151f70522705287051770017700177001770017700137000c70000700
010200002067021670316602f65031650336503365033650386503f6503f650326502f6502f650006002f6502e6502d650006002b650296502760024650216001e65019600116500a60000630066000161000010
0002000000373016732b3730167300473233731c26301663053631a26301663016530d253024531e3530164300343054431c2430163325333016330033325423016230162309323016231d313016131021300413
0003000017630106300e6500e6301063213652186521e6522a6523663236632306323062221622126220661200612006120161200612006150060000600006000060000600006000060000600006000060000600
190100002c2502b6202a2502962028250276202625025620242502362022250216202025000600000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
000200002e5502e5503555035550166003a5503a55037500345003350034500385000050000500005000050000500005000050000500005000050000500005000050000500005000050000500005000050000500
000100002a3502a5102a515245653005030510305152a565361503651036515365053450029500295002f5003f500335003450029500295002f5003f500335003450029500295002f5003f500005000050000500
011600000042500415094250a4250042500415094250a42500425094253f2050a42508425094250a425074250c4250a42503425004150c4250a42503425004150c42500415186150042502425024250342504425
011600000c0330c4130f54510545186150c0330f545105450c0330f5450c41310545115450f545105450c0230c0330c4131554516545186150c03315545165450c0330c5450f4130f4130e5450e5450f54510545
0116000005425054150e4250f42505425054150e4250f425054250e4253f2050f4250d4250e4250f4250c4250a4250a42513425144150a4250a42513425144150a42509415086150741007410074120441101411
011600000c0330c4131454515545186150c03314545155450c033145450c413155451654514545155450c0230c0330c413195451a545186150c033195451a5451a520195201852017522175220c033186150c033
010b00200c03324510245102451024512245122751127510186151841516215184150c0031841516215134150c033114151321516415182151b4151d215224151861524415222151e4151d2151c4151b21518415
011400001051512515150151a5151051512515150151a5151051512515150151a5151051512515150151a5151051512515170151c5151051512515170151c5151051512515160151c5151051512515160151c515
011400000c0330253502525020450e6150252502045025250c0330253502525020450e6150252502045025250c0330252502045025350e6150204502535025250c0330253502525020450e615025250204502525
011400002c7252c0152c7152a0252a7152a0152a7152f0152c7252c0152c7152801525725250152a7252a0152072520715207151e7251e7151e7151e715217152072520715207151e7251e7151e7151e7151e715
011400000c0330653506525060450e6150652506045065250c0330653506525060450e6150652506045065250c0330952509045095350e6150904509535095250c0330953509525090450e615095250904509525
0114000020725200152071520015217252101521715210152c7252c0152c7152c0152a7252a0152a7152a015257252501525715250152672526015267153401532725310152d715280152672525015217151c015
010e000005145185111c725050250c12524515185150c04511045185151d515110250c0451d5151d0250c0450a0451a015190150a02505145190151a015050450c0451d0151c0150012502145187150414518715
010e000021745115152072521735186152072521735186052d7142b7142971426025240351151521035115151d0451c0051c0251d035186151c0251d035115151151530715247151871524716187160c70724717
010e000002145185111c72502125091452451518515090250e045185151d5150e025090451d5151d025090450a0451a015190150a02505045190151a015050450c0451d0151c0150012502145187150414518715
010e000029045000002802529035186152802529035000001a51515515115150e51518615000002603500000240450000023025240351861523025240350000015515185151c51521515186150c615280162d016
010e000002145185112072521025090452451518515090450e04521515265150e025090451d5151d01504045090451d01520015210250414520015210250404509045280152d0150702505145187150414518715
000200003f6142646525361242512345122341212413f6041f3050000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
010d00200c0331b51119515195152071220712145151451518615317151d5151d515125050c03314515145150c0330150519515195150d517205161451514515186153171520515205150d5110c033145150c033
011a00000a7340a02511734110250d7340d02505734050250673406025147341402511734110250d7340d0250a7340a02511734110250d7340d02508734080250373403025127341202511734110250d7340d025
010d00200c0331b511295122951220712207122c5102c51018615315143151531514295150c03329515295150c0330150525515255150d517205162051520515186153171520515205150d5110c033145150c033
01180000021100211002110021120e1140e1100e1100e1120d1140d1100d1100d1120d1120940509110091120c1100c1100c1100c1120b1110b1100b1100b1120a1100a1100a1100a11209111091100911009112
01180000117201172011722117221d7201d7201d7221d7221c7211c7201c7201c7201c7221c72218720187221b7211b7201b7201b7201b7221b7221d7221d7221a7201a7201a7201a7201a7221a7221672016722
011800001972019720197221972218720187201872018720147201472015720157201f7211f7201d7201d7201c7201c7201c7221c7221a7201a7201a7221a7251a7201a7201a7221a72219721197201972219722
011800001a7201a7201a7221a7221c7201c7201c7221c7221e7201e7202172021720247212472023720237202272022720227202272022722227221f7201f7202272122720227202272221721217202172221722
0118000002114021100211002112091140911009110091120e1140e1100c1100c1120911209110081100811207110071100711007112061110611006110061120111101110011100111202111021100211002112
0118000020720207202072220722217202172021722217222b7212b72029720297202872128720267202672526720267202672026720267222672228721287202672026720267202672225721257202572225722
010e00000c0231951517516195150c0231751519516175150c0231951517516195150c0231751519516175150c023135151f0111f5110c0231751519516175150c0231e7111e7102a7100c023175151951617515
010e000000130070200c51000130070200a51000130070200c51000130070200a5200a5200a5120a5120a51200130070200c51000130070200a51000130070200c510001300b5200a5200a5200a5120a5120a512
010e00000c0231e5151c5161e5150c0231c5151e5161c5150c0231e5151c5161e5150c0231c5151e5161c5150c0230c51518011185110c0231c5151e5161c5150c0231e7111e7102a7100c023175151951617515
010e0000051300c02011010051300c0200f010051300c02011010051300c0200f0200f0200f0120f0120f012061300d02012010071300e02013010081300f0201503012020140101201015030120201401012010
010700000c5370f0370c5270f0270f537120370f527120271e537230371e527230272f537260372f52726027165371903716527190271c537190371c527210271c53621036245262102624536330362452633026
018800000074400730007320073200730007300073200732007300073200730007320073000732007320073200732007300073000730007320073000730007300073200732007300073000732007300073200732
01640020070140801107011060110701108011070110601100013080120701106511070110801707012060110c013080120701106011050110801008017005350053408010070110601100535080170701106011
018800000073000730007320073200730007300073200732007300073200730007320073000732007320073200732007300073000730007320073000730007300073200732007300073000732007300073200732
0164002006510075110851707512060110c0130801207011060110501108017070120801107011060110701108011075110651100523080120701108017005350053408012070110601100535080170701106511
011800001d5351f53516525275151d5351f53516525275151f5352053518525295151f5352053518525295151f5352053517525295151f5352053517525295151d5351f53516525275151d5351f5351652527515
010c00200c0330f13503130377140313533516337140c033306150c0330313003130031253e5153e5150c1430c043161340a1351b3130a1353a7143a7123a715306153e5150313003130031251b3130c0331b313
010c00200c0331413508130377140813533516337140c033306150c0330813008130081253e5153e5150c1330c0430f134031351b313031353a7143a7123a715306153e5150313003130031251b3130c0333e515
011800001f5452253527525295151f5452253527525295151f5452253527525295151f5452253527525295151f5452353527525295151f5452353527525295151f5452253527525295151f545225352752529515
010c002013035165351b0351d53513025165251b0251d52513015165151b0151d51513015165151b0151d51513015165151b0151d51513015165151b0151d51513015165151b0151d51513015165251b0351d545
011200000843508435122150043530615014351221502435034351221508435084353061512215054250341508435084350043501435306150243512215034351221512215084350843530615122151221524615
011200000c033242352323524235202351d2352a5111b1350c0331b1351d1351b135201351d135171350c0330c0332423523235202351d2351b235202352a5110c03326125271162c11523135201351d13512215
0112000001435014352a5110543530615064352a5110743508435115152a5110d43530615014352a511084150d4350d4352a5110543530615064352a5110743508435014352a5110143530615115152a52124615
011200000c033115152823529235282352923511515292350c0332823529216282252923511515115150c0330c033115151c1351d1351c1351d135115151d1350c03323135115152213523116221352013522135
0112000001435014352a5110543530615064352a5110743508435115152a5110d435306150143502435034350443513135141350743516135171350a435191351a1350d4351c1351d1351c1351d1352a5001e131
011200000c033115152823529235282352923511515292350c0332823529216282252923511515115150c0330c033192351a235246151c2351d2350c0331f235202350c033222352323522235232352a50030011
000600000b07012741127350c07013741137350d07014741147350f0701674116735182001840018300185021800512200122050a2000a4000a3000a0050a70500000000000d0001400014005000000000000000
000300000c7500f041130311312500000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
000100000905009040090400903009031090310902109021090210a0210b0210b0210c0210d0200e0210f02111011120111c0011a0011700116001140011200111001100010d0010d00100001000010000100001
000100000c1500e0511105114051170511705014051120510f0510c15100100001000010000100001000010000100001000010000100001000010000100001000010000100001000010000100001000010000100
0004000036630236701f6711c6511b6511b6511a6511a6511a630176310e631066310463102631016310063100631006110061100611006110061100611006110061101600006000060000300003000030000300
010200001c620385503455031550305502e5502d5501d6201d6201d6001d600000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00010000006500065000650006551305014050140501405014050140501405013050110500e0500b0500905008050070500605005050050500505006050070500105001030010230000000000000000000000000
010200002f3402f3412f33136334363413634136331363313632136321363213631136315383003f3000030000300003000030000300003000030000300003000030000300003000030000300003000030000300
010900000864514645070450654502204006050550005500266002460023600216001f6001d6001c6001a60018600176001660015600146000030000300003000030000300003000030000300003000030000300
__music__
04 00014344
04 02034344
00 00014344
00 00014344
00 02034344
02 02034344
00 04424344
00 04424344
00 04054344
00 04054344
00 04054344
00 04054344
00 06074344
00 08094344
01 0a0b4344
00 0c0d4344
00 0a0e4344
02 0c0e4344
00 10424344
01 100f4344
00 100f4344
00 10114344
00 12114344
02 12134344
01 14154344
00 14154344
00 16154344
00 16154344
00 18174344
02 16174344
00 19424344
01 191a4344
00 191a4344
00 1b1a4344
00 191c4344
02 1b1c4344
01 1d1e4344
00 1d1f4344
00 1d1e4344
00 1d1f4344
00 21204344
02 1d224344
00 27424344
01 24234344
00 24234344
02 26254344
01 28294344
03 2a2b4344
01 2d304344
00 2e304344
00 2d304344
00 2e304344
00 2d2c4344
00 2d2c4344
02 2e2f4344
01 31324344
00 31324344
00 33344344
02 35364344
00 7778437f
00 7778437f
00 797b437f
00 797c437f
02 7a7d437f
