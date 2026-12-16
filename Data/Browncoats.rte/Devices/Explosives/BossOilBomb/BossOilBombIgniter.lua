function Create(self)
	self.explodeTimer = Timer();
	self.partList = {};

	self.explodeTime = 1500;
	self.numOfParticles = 50;
	self.particlesPerOil = 10;

	self:EraseFromTerrain();

	for i = 1, self.numOfParticles do
		local fuel = CreateMOPixel("Browncoat Boss Oil Bomb Fuel");
		fuel.Pos = self.Pos;
		fuel.Vel = Vector(math.random(20), 0):RadRotate(math.pi * 2 * math.random()) + self.Vel;
		MovableMan:AddParticle(fuel);
		--A deleted MO's memory goes to the next MO of its class, so the fuel and what it sticks to are kept by UniqueID.
		self.partList[i] = { uniqueID = fuel.UniqueID, queue = math.abs(fuel.Vel.X - self.Vel.X) * TimerMan.DeltaTimeMS };

		if i < self.numOfParticles * 0.5 then
			local part = CreateMOSParticle("Oil Spray Particle");
			part.Pos = self.Pos;
			part.Lifetime = part.Lifetime*RangeRand(0.8, 1.2);
			part.Vel = fuel.Vel;
			MovableMan:AddParticle(part);
		end
	end

	self.toPlaySound = true;
	if self:NumberValueExists("Secondary") then
		self.toPlaySound = false;
	end
end

--This moves and deletes the fuel it spilled, which other threads may be looking at, so it isn't a ThreadedUpdate.
function Update(self)
	self.ToSettle = false;
	self.ToDelete = false;

	if self.explodeTimer:IsPastSimMS(self.explodeTime) then
		if self.toPlaySound == true then
			self.toPlaySound = false;
			local sfx = CreateMOSRotating("Browncoat Boss Oil Bomb Ignition");
			sfx.Pos = self.Pos;
			sfx:GibThis();
			MovableMan:AddParticle(sfx);
		end

		local partsLeft = 0;
		for i = 1, #self.partList do
			local fuelEntry = self.partList[i];
			local fuel = fuelEntry and MovableMan:FindObjectByUniqueID(fuelEntry.uniqueID);
			if fuel then
				if self.explodeTimer:IsPastSimMS(self.explodeTime + fuelEntry.queue) then
					local target = fuelEntry.targetID and MovableMan:FindObjectByUniqueID(fuelEntry.targetID);
					local fire = CreatePEmitter("Flame ".. math.random(2) .." Hurt Browncoat Boss Oil Bomb");
					fire.Team = self.Team;
					if target and target.ID ~= rte.NoMOID and not target.ToDelete then
						fire.Pos = target.Pos + fuelEntry.stickOffset;
						fire.Vel = Vector(-fuelEntry.stickOffset.X, -fuelEntry.stickOffset.Y):SetMagnitude(3);
					else
						fire.Pos = Vector(fuel.Pos.X, fuel.Pos.Y);
						fire.Vel = self.Vel;
						fire.Lifetime = math.random(14000, 16000);
					end

					MovableMan:AddParticle(fire);
					for j = 1, self.particlesPerOil do
						local firePar;
						if j > self.particlesPerOil * 0.5 then
							firePar = CreateMOPixel("Ground Fire Burn Particle");
							firePar.Team = self.Team;
							firePar.IgnoresTeamHits = true;
							firePar.Vel = self.Vel + Vector(RangeRand(-20, 20), -math.random(-10, 30));
						else
							firePar = CreateMOSParticle("Flame Smoke 2");
							firePar.Team = self.Team;
							firePar.Vel = self.Vel + Vector(math.random() * j, 0):RadRotate(math.random() * math.pi * 2);
							firePar.Lifetime = math.random(500, 1000);
							firePar.GlobalAccScalar = RangeRand(-0.6, -0.1);
						end
						firePar.Pos = Vector(fuel.Pos.X, fuel.Pos.Y);
						MovableMan:AddParticle(firePar);
					end
					
					fuel.ToDelete = true;
				else
					partsLeft = partsLeft + 1;
				end
			end
		end

		if partsLeft == 0 then
			self.ToDelete = true;
		end
	else
		--Look for targets to douse with fuel
		for i = 1, #self.partList do
			local fuelEntry = self.partList[i];
			local fuel = fuelEntry and MovableMan:FindObjectByUniqueID(fuelEntry.uniqueID);
			if fuel then
				local target = fuelEntry.targetID and MovableMan:FindObjectByUniqueID(fuelEntry.targetID);

				if target and target.ID ~= rte.NoMOID and not target.ToDelete then

					if math.random() < 0.01 then
						fuel.Vel = target.Vel;
						fuel.Pos = target.Pos + Vector(fuelEntry.stickOffset.X, fuelEntry.stickOffset.Y):RadRotate(target.RotAngle - fuelEntry.targetStickAngle);
					end
				else
					fuelEntry.targetID = nil;
					local velNum = math.ceil(math.sqrt(fuel.Vel.Magnitude + 1));

					local mocheck = SceneMan:CastMORay(fuel.Pos, Vector(velNum, 0):RadRotate(fuel.Vel.AbsRadAngle), fuel.ID, -2, rte.airID, true, 1);
					if mocheck ~= rte.NoMOID then
						local mo = MovableMan:GetMOFromID(MovableMan:GetMOFromID(mocheck).ID);
						if mo and mo.Team ~= self.Team and mo.PresetName ~= self.PresetName then

							fuelEntry.targetID = mo.UniqueID;

							fuelEntry.targetStickAngle = mo.RotAngle;

							fuelEntry.stickOffset = SceneMan:ShortestDistance(mo.Pos, fuel.Pos, SceneMan.SceneWrapsX) * 0.8;
						end
					end
				end
			else
				self.partList[i] = nil;
			end
		end
	end
end