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
