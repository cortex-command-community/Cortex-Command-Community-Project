function Create(self)
	self.mapWrapsX = SceneMan.SceneWrapsX;
	self.climbTimer = Timer();
	self.mouseClimbTimer = Timer();
	self.actionMode = 0;	-- 0 = start, 1 = flying, 2 = grab terrain, 3 = grab MO
	self.climb = 0;
	self.canRelease = false;

	self.tapTimer = Timer();
	self.tapCounter = 0;
	self.didTap = false;
	self.canTap = false;

	self.fireVel = 40;	-- This immediately overwrites the .ini FireVel
	self.maxLineLength = 500;
	self.setLineLength = 0;
	self.lineStrength = 40;	-- How much "force" the rope can take before breaking

	self.limitReached = false;
	self.stretchMode = false;	-- Alternative elastic pull mode a là Liero
	self.stretchPullRatio = 0.1;
	self.pieSelection = 0;	-- 0 is nothing, 1 is full retract, 2 is partial retract, 3 is partial extend, 4 is full extend

	self.climbDelay = 10;	-- MS time delay between "climbs" to keep the speed consistant
	self.tapTime = 150;	-- Maximum amount of time between tapping for claw to return
	self.tapAmount = 2;	-- How many times to tap to bring back rope
	self.mouseClimbLength = 250;	-- How long to climb per mouse wheel for mouse users
	self.climbInterval = 3.5;	-- How many pixels the rope retracts / extends at a time
	self.autoClimbIntervalA = 4.0;	-- How many pixels the rope retracts / extends at a time when auto-climbing (fast)
	self.autoClimbIntervalB = 2.0;	-- How many pixels the rope retracts / extends at a time when auto-climbing (slow)

	self.stickSound = CreateSoundContainer("Grapple Gun Claw Stick", "Base.rte");
	self.clickSound = CreateSoundContainer("Grapple Gun Click", "Base.rte");
	self.returnSound = CreateSoundContainer("Grapple Gun Return", "Base.rte");

	--TODO: Rewrite this junk
	local parentGun, parent;
	for gun in MovableMan:GetMOsInRadius(self.Pos, 50) do
		if gun and gun.ClassName == "HDFirearm" and gun.PresetName == "Grapple Gun" and SceneMan:ShortestDistance(self.Pos, ToHDFirearm(gun).MuzzlePos, self.mapWrapsX):MagnitudeIsLessThan(5) then
			parentGun = ToHDFirearm(gun);
			parent = MovableMan:GetMOFromID(gun.RootID);
			if MovableMan:IsActor(parent) then
				parent = ToActor(parent);
				if IsAHuman(parent) then
					parent = ToAHuman(parent);
				elseif IsACrab(parent) then
					parent = ToACrab(parent);
				end

				self.Vel = (parent.Vel * 0.5) + Vector(self.fireVel, 0):RadRotate(parent:GetAimAngle(true));
				parentGun:RemoveNumberValue("GrappleMode");
				for part in parent.Attachables do
					local radcheck = SceneMan:ShortestDistance(parent.Pos, part.Pos, self.mapWrapsX).Magnitude + part.Radius;
					if self.parentRadius == nil or radcheck > self.parentRadius then
						self.parentRadius = radcheck;
					end
				end

				self.actionMode = 1;
			end
			break;
		end
	end

	if parentGun == nil then	-- Failed to find our gun, abort
		self.ToDelete = true;
	else
		--A deleted object's memory goes to the next object of its class, so the gun and its user are found again by their UniqueIDs instead of kept.
		self.parentGunID = parentGun.UniqueID;
		self.parentID = parent and parent.UniqueID;
	end
end
function Update(self)
	--A deleted object's memory goes to the next object of its class, so the gun, its user, the hooked object and the crank sound are found again by their UniqueIDs instead of kept.
	local parentGun = self.parentGunID and MovableMan:FindObjectByUniqueID(self.parentGunID);
	parentGun = parentGun and IsHDFirearm(parentGun) and ToHDFirearm(parentGun) or nil;
	local parent = self.parentID and MovableMan:FindObjectByUniqueID(self.parentID);
	parent = parent and IsMOSRotating(parent) and ToMOSRotating(parent) or nil;
	local target = self.targetID and MovableMan:FindObjectByUniqueID(self.targetID);

	if parent and parent:HasObject("Grapple Gun") then
		local controller;
		local startPos = parent.Pos;

		self.ToDelete = false;
		self.ToSettle = false;

		self.lineVec = SceneMan:ShortestDistance(parent.Pos, self.Pos, self.mapWrapsX);
		self.lineLength = self.lineVec.Magnitude;

		if parentGun and parentGun.ID ~= rte.NoMOID then
			parent = ToMOSRotating(MovableMan:GetMOFromID(parentGun.RootID));
			self.parentID = parent.UniqueID;

			if parentGun.Magazine then
				parentGun.Magazine.Scale = 0;
			end
			startPos = parentGun.Pos;
			local flipAng = parent.HFlipped and 3.14 or 0;
			parentGun.RotAngle = self.lineVec.AbsRadAngle + flipAng;

			local mode = parentGun:GetNumberValue("GrappleMode");

			if mode ~= 0 then
				self.pieSelection = mode;
				parentGun:RemoveNumberValue("GrappleMode");
			end

			if parentGun.FiredFrame then
				if self.actionMode == 1 then
					self.ToDelete = true;
				else
					self.canRelease = true;
				end
			end

			if parentGun.FiredFrame and self.canRelease and (Vector(parentGun.Vel.X, parentGun.Vel.Y) ~= Vector(0, -1) or parentGun:IsActivated()) then
				self.ToDelete = true;
			end
		end

		if IsAHuman(parent) then
			parent = ToAHuman(parent);
			-- We now have a user that controls this grapple
			controller = parent:GetController();
			-- Point the gun towards the hook if our user is holding it
			if (parentGun and parentGun.ID ~= rte.NoMOID) and (parentGun:GetRootParent().ID == parent.ID) then
				if parent:IsPlayerControlled() then
					if controller:IsState(Controller.WEAPON_RELOAD) then
						self.ToDelete = true;
					end
					if parentGun.Magazine then
						parentGun.Magazine.RoundCount = 0;
					end
				end
				local offset = Vector(self.lineLength, 0):RadRotate(parent.FlipFactor * (self.lineVec.AbsRadAngle - parent:GetAimAngle(true)));
				parentGun.StanceOffset = offset;
				if parent.EquippedItem and parent.EquippedItem.ID == parentGun.ID and (parent.Vel:MagnitudeIsLessThan(5) and controller:IsState(Controller.AIM_SHARP)) then
					parentGun.RotAngle = parent:GetAimAngle(false) * parentGun.FlipFactor;
					startPos = parent.Pos;
				else
					parentGun.SharpStanceOffset = offset;
				end
			end
			-- Prevent the user from spinning like crazy
			if parent.Status > Actor.STABLE then
				parent.AngularVel = parent.AngularVel/(1 + math.abs(parent.AngularVel) * 0.01);
			end
		elseif parentGun then	-- If the gun is by itself, hide the HUD
			parentGun.HUDVisible = false;
		end
		-- Add sound when extending / retracting
		local crankSound = self.crankSoundID and MovableMan:FindObjectByUniqueID(self.crankSoundID);
		if crankSound and IsAEmitter(crankSound) then
			crankSound = ToAEmitter(crankSound);
			crankSound.PinStrength = 1000;
			crankSound.ToDelete = false;
			crankSound.ToSettle = false;
			crankSound.Pos = startPos;
			if self.lastSetLineLength ~= self.setLineLength then
				crankSound:EnableEmission(true);
			else
				crankSound:EnableEmission(false);
			end
		else
			crankSound = CreateAEmitter("Grapple Gun Sound Crank");
			crankSound.Pos = startPos;
			MovableMan:AddParticle(crankSound);
			self.crankSoundID = crankSound.UniqueID;
		end

		self.lastSetLineLength = self.setLineLength;

		if self.actionMode == 1 then	-- Hook is in flight
			self.rayVec = Vector();
			-- Stretch mode: gradually retract the hook for a return hit
			if self.stretchMode then
				self.Vel = self.Vel - Vector(self.lineVec.X, self.lineVec.Y):SetMagnitude(math.sqrt(self.lineLength) * self.stretchPullRatio/2);
			end
			local length = math.sqrt(self.Diameter + self.Vel.Magnitude);
			-- Detect terrain and stick if found
			local ray = Vector(length, 0):RadRotate(self.Vel.AbsRadAngle);
			if SceneMan:CastStrengthRay(self.Pos, ray, 0, self.rayVec, 0, rte.airID, self.mapWrapsX) then
				self.actionMode = 2;
			else	-- Detect MOs and stick if found
				local moRay = SceneMan:CastMORay(self.Pos, ray, parent.ID, -2, rte.airID, false, 0);
				if moRay ~= rte.NoMOID then
					target = MovableMan:GetMOFromID(moRay);
					self.targetID = target.UniqueID;
					-- Treat pinned MOs as terrain
					if target.PinStrength > 0 then
						self.actionMode = 2;
					else
						self.stickPosition = SceneMan:ShortestDistance(target.Pos, self.Pos, self.mapWrapsX);
						self.stickRotation = target.RotAngle;
						self.stickDirection = self.RotAngle;
						self.actionMode = 3;
					end
					-- Inflict damage
					local part = CreateMOPixel("Grapple Gun Damage Particle");
					part.Pos = self.Pos;
					part.Vel = SceneMan:ShortestDistance(self.Pos, target.Pos, self.mapWrapsX):SetMagnitude(self.Vel.Magnitude);
					MovableMan:AddParticle(part);
				end
			end

			if self.actionMode > 1 then
				self.stickSound:Play(self.Pos);
				self.setLineLength = math.floor(self.lineLength);
				self.Vel = Vector();
				self.PinStrength = 1000;
				self.Frame = 1;
			end

			if self.lineLength > self.maxLineLength then
				if self.limitReached == false then
					self.limitReached = true;
					self.clickSound:Play(startPos);
				end
				local movetopos = parent.Pos + (self.lineVec):SetMagnitude(self.maxLineLength);
				if self.mapWrapsX == true then
					if movetopos.X > SceneMan.SceneWidth then
						movetopos = Vector(movetopos.X - SceneMan.SceneWidth, movetopos.Y);
					elseif movetopos.X < 0 then
						movetopos = Vector(SceneMan.SceneWidth + movetopos.X, movetopos.Y);
					end
				end
				self.Pos = movetopos;

				local pullamountnumber = math.abs(-self.lineVec.AbsRadAngle + self.Vel.AbsRadAngle)/6.28;
				self.Vel = self.Vel - self.lineVec:SetMagnitude(self.Vel.Magnitude * pullamountnumber);
			end
		elseif self.actionMode > 1 then	-- Hook has stuck
			-- Actor mass and velocity affect pull strength negatively, rope length affects positively (diminishes the former)
			local parentForces = 1 + (parent.Vel.Magnitude * 10 + parent.Mass)/(1 + self.lineLength);
			local terrVector = Vector();
			-- Check if there is terrain between the hook and the user
			if self.parentRadius ~= nil then
				self.terrcheck = SceneMan:CastStrengthRay(parent.Pos, self.lineVec:SetMagnitude(self.parentRadius), 0, terrVector, 2, rte.airID, self.mapWrapsX);
			else
				self.terrcheck = false;
			end

			-- Control automatic extension and retraction
			if self.pieSelection ~= 0 and self.climbTimer:IsPastSimMS(self.climbDelay) then
				self.climbTimer:Reset();

				if self.pieSelection == 1 then

					if self.setLineLength > self.autoClimbIntervalA and self.terrcheck == false then
						self.setLineLength = self.setLineLength - (self.autoClimbIntervalA/parentForces);
					else
						self.pieSelection = 0;
					end
				elseif self.pieSelection == 2 then
					if self.setLineLength < (self.maxLineLength - self.autoClimbIntervalB) then
						self.setLineLength = self.setLineLength + self.autoClimbIntervalB;
					else
						self.pieSelection = 0;
					end
				end
			end

			-- Control the rope if the user is holding the gun
			if parentGun and parentGun.ID ~= rte.NoMOID and controller then
				-- These forces are to help the user nudge across obstructing terrain
				local nudge = math.sqrt(self.lineVec.Magnitude + parent.Radius)/(10 + parent.Vel.Magnitude);
				-- Retract automatically by holding fire or control the rope through the pie menu
				if parentGun:IsActivated() and self.climbTimer:IsPastSimMS(self.climbDelay) then
					self.climbTimer:Reset();
					if self.pieSelection == 0 and parentGun:IsActivated() then

						if self.setLineLength > self.autoClimbIntervalA and self.terrcheck == false then
							self.setLineLength = self.setLineLength - (self.autoClimbIntervalA/parentForces);
						else
							parentGun:RemoveNumberValue("GrappleMode");
							self.pieSelection = 0;
							if self.terrcheck ~= false then
								-- Try to nudge past terrain
								local aimvec = Vector(self.lineVec.Magnitude, 0):SetMagnitude(nudge):RadRotate((self.lineVec.AbsRadAngle + parent:GetAimAngle(true))/2 + parent.FlipFactor * 0.7);
								parent.Vel = parent.Vel + aimvec;
							end
						end
					elseif self.pieSelection == 2 then
						if self.setLineLength < (self.maxLineLength - self.autoClimbIntervalB) then
							self.setLineLength = self.setLineLength + self.autoClimbIntervalB;
						else
							parentGun:RemoveNumberValue("GrappleMode");
							self.pieSelection = 0;
						end
					end
				end

				-- Hold crouch to control rope manually
				if controller:IsState(Controller.BODY_PRONE) then
					if self.climb == 1 or self.climb == 2 then
						if self.climbTimer:IsPastSimMS(self.climbDelay) then
							self.climbTimer:Reset();
							if self.pieSelection == 0 then
								if self.climb == 1 then
									self.setLineLength = self.setLineLength - (self.climbInterval/parentForces);
								elseif self.climb == 2 then
									self.setLineLength = self.setLineLength + self.climbInterval;
								end
							end

							self.climb = 0;
						end
					elseif self.climb == 3 or self.climb == 4 then
						if self.climbTimer:IsPastSimMS(self.mouseClimbLength) then
							self.climbTimer:Reset();
							self.mouseClimbTimer:Reset();
							self.climb = 0;
						else
							if self.mouseClimbTimer:IsPastSimMS(self.climbDelay) then
								self.mouseClimbTimer:Reset();
								if self.climb == 3 then
									if (self.setLineLength-self.climbInterval) >= 0 and self.terrcheck == false then
										self.setLineLength = self.setLineLength - (self.climbInterval/parentForces);

									elseif self.terrcheck ~= false then
										-- Try to nudge past terrain
										local aimvec = Vector(self.lineVec.Magnitude, 0):SetMagnitude(nudge):RadRotate((self.lineVec.AbsRadAngle + parent:GetAimAngle(true))/2 + parent.FlipFactor * 0.7);
										parent.Vel = parent.Vel + aimvec;
									end
								elseif self.climb == 4 then
									if (self.setLineLength+self.climbInterval) <= self.maxLineLength then
										self.setLineLength = self.setLineLength + self.climbInterval;
									end
								end
							end
						end
					end

					if controller:IsMouseControlled() then
						controller:SetState(Controller.WEAPON_CHANGE_NEXT, false);
						controller:SetState(Controller.WEAPON_CHANGE_PREV, false);
						if controller:IsState(Controller.SCROLL_UP) then
							self.climbTimer:Reset();
							self.climb = 3;
						end

						if controller:IsState(Controller.SCROLL_DOWN) then
							self.climbTimer:Reset();
							self.climb = 4;
						end
					elseif controller:IsMouseControlled() == false then
						if controller:IsState(Controller.HOLD_UP) then
							if self.setLineLength > self.climbInterval and self.terrcheck == false then
								self.climb = 1;
							elseif self.terrcheck ~= false then
								-- Try to nudge past terrain
								local aimvec = Vector(self.lineVec.Magnitude, 0):SetMagnitude(nudge):RadRotate((self.lineVec.AbsRadAngle + parent:GetAimAngle(true))/2 + parent.FlipFactor * 0.7);
								parent.Vel = parent.Vel + aimvec;
							end
						end

						if controller:IsState(Controller.HOLD_DOWN) and self.setLineLength < (self.maxLineLength-self.climbInterval) then
							self.climb = 2;
						end
					end
					controller:SetState(Controller.AIM_UP, false);
					controller:SetState(Controller.AIM_DOWN, false);
				end
			end

			if self.actionMode == 2 then	-- Stuck terrain
				if self.stretchMode then
					local pullVec = self.lineVec:SetMagnitude(0.15 * math.sqrt(self.lineLength)/parentForces);
					parent.Vel = parent.Vel + pullVec;
				elseif self.lineLength > self.setLineLength then
					local hookVel = SceneMan:ShortestDistance(Vector(self.PrevPos.X, self.PrevPos.Y), Vector(self.Pos.X, self.Pos.Y), self.mapWrapsX);

					local pullAmountNumber = self.lineVec.AbsRadAngle - parent.Vel.AbsRadAngle;
					if pullAmountNumber < 0 then
						pullAmountNumber = pullAmountNumber * -1;
					end

					pullAmountNumber = pullAmountNumber/6.28;
					parent:AddAbsForce(self.lineVec:SetMagnitude(((self.lineLength - self.setLineLength)^3) * pullAmountNumber) + hookVel:SetMagnitude(math.pow(self.lineLength - self.setLineLength, 2) * 0.8), parent.Pos);

					local moveToPos = self.Pos + (self.lineVec * -1):SetMagnitude(self.setLineLength);
					if self.mapWrapsX == true then
						if moveToPos.X > SceneMan.SceneWidth then
							moveToPos = Vector(moveToPos.X - SceneMan.SceneWidth, moveToPos.Y);
						elseif moveToPos.X < 0 then
							moveToPos = Vector(SceneMan.SceneWidth + moveToPos.X, moveToPos.Y);
						end
					end

					parent.Pos = moveToPos;

					local pullAmountNumber = math.abs(self.lineVec.AbsRadAngle - parent.Vel.AbsRadAngle)/6.28;
					-- Break the rope if the forces are too high
					if (parent.Vel - self.lineVec:SetMagnitude(parent.Vel.Magnitude * pullAmountNumber)):MagnitudeIsGreaterThan(self.lineStrength) then
						self.ToDelete = true;
					end

					parent.Vel = parent.Vel + self.lineVec;
				end

			elseif self.actionMode == 3 then	-- Stuck MO
				if target and target.ID ~= rte.NoMOID then
					self.Pos = target.Pos + Vector(self.stickPosition.X, self.stickPosition.Y):RadRotate(target.RotAngle - self.stickRotation);
					self.RotAngle = self.stickDirection + (target.RotAngle - self.stickRotation);

					local jointStiffness;
					local pullTarget = target;
					if pullTarget.ID ~= pullTarget.RootID then
						local mo = pullTarget:GetRootParent();
						if mo.ID ~= rte.NoMOID and IsAttachable(pullTarget) then
							-- It's best to apply all the forces to the parent instead of utilizing JointStiffness
							pullTarget = mo;
						end
					end

					if self.stretchMode then
						local pullVec = self.lineVec:SetMagnitude(self.stretchPullRatio * math.sqrt(self.lineLength)/parentForces);
						parent.Vel = parent.Vel + pullVec;

						local targetForces = 1 + (pullTarget.Vel.Magnitude * 10 + pullTarget.Mass)/(1 + self.lineLength);
						pullTarget.Vel = pullTarget.Vel - (pullVec) * parentForces/targetForces;
					elseif self.lineLength > self.setLineLength then
						-- Take wrapping to account, treat all distances relative to hook
						local parentPos = pullTarget.Pos + SceneMan:ShortestDistance(pullTarget.Pos, parent.Pos, self.mapWrapsX);
						-- Add forces to both user and the pullTarget MO
						local hookVel = SceneMan:ShortestDistance(Vector(self.PrevPos.X, self.PrevPos.Y), Vector(self.Pos.X, self.Pos.Y), self.mapWrapsX);

						local pullAmountNumber = self.lineVec.AbsRadAngle - parent.Vel.AbsRadAngle;
						if pullAmountNumber < 0 then
							pullAmountNumber = pullAmountNumber * -1;
						end
						pullAmountNumber = pullAmountNumber/6.28;
						parent:AddAbsForce(self.lineVec:SetMagnitude(((self.lineLength - self.setLineLength)^3) * pullAmountNumber) + hookVel:SetMagnitude(math.pow(self.lineLength - self.setLineLength, 2) * 0.8), parent.Pos);

						pullAmountNumber = (self.lineVec * -1).AbsRadAngle - (hookVel).AbsRadAngle;
						if pullAmountNumber < 0 then
							pullAmountNumber = pullAmountNumber * -1;
						end
						pullAmountNumber = pullAmountNumber/6.28;
						local targetforce = ((self.lineVec * -1):SetMagnitude(((self.lineLength - self.setLineLength)^3) * pullAmountNumber) + (self.lineVec * -1):SetMagnitude(math.pow(self.lineLength - self.setLineLength, 2) * 0.8));

						pullTarget:AddAbsForce(targetforce, self.Pos);--pullTarget.Pos + SceneMan:ShortestDistance(pullTarget.Pos, self.Pos, self.mapWrapsX));
						pullTarget.AngularVel = pullTarget.AngularVel * 0.99;
					end
				else	-- Our MO has been destroyed, return hook
					self.ToDelete = true;
				end
			end
		end

		-- Double tapping crouch retrieves the hook
		if controller and controller:IsState(Controller.BODY_PRONE) then
			self.pieSelection = 0;
			if self.canTap == true then
				controller:SetState(Controller.BODY_PRONE, false);
				self.climb = 0;
				if parentGun ~= nil and parentGun.ID ~= rte.NoMOID then
					parentGun:RemoveNumberValue("GrappleMode");
				end

				self.tapTimer:Reset();
				self.didTap = true;
				self.canTap = false;
				self.tapCounter = self.tapCounter + 1;
			end
		else
			self.canTap = true;
		end

		if self.tapTimer:IsPastSimMS(self.tapTime) then
			self.tapCounter = 0;
		else
			if self.tapCounter >= self.tapAmount then
				self.ToDelete = true;
			end
		end

		-- Fine tuning: take the seam into account when drawing the rope
		local drawPos = parent.Pos + self.lineVec:SetMagnitude(self.lineLength);
		if self.ToDelete == true then
			drawPos = parent.Pos + (self.lineVec * 0.5);
			if parentGun and parentGun.Magazine then
				-- Show the magazine as if the hook is being retracted
				parentGun.Magazine.Pos = drawPos;
				parentGun.Magazine.Scale = 1;
				parentGun.Magazine.Frame = 0;
			end
			self.returnSound:Play(drawPos);
		end
		
		PrimitiveMan:DrawLinePrimitive(startPos, drawPos, 249);
	elseif parentGun then
		self.parentID = parentGun.UniqueID;
	else
		self.ToDelete = true;
	end
end
function Destroy(self)
	local crankSound = self.crankSoundID and MovableMan:FindObjectByUniqueID(self.crankSoundID);
	if crankSound then
		crankSound.ToDelete = true;
	end
	local parentGun = self.parentGunID and MovableMan:FindObjectByUniqueID(self.parentGunID);
	if parentGun and parentGun.ID ~= rte.NoMOID then
		parentGun.HUDVisible = true;
		parentGun:RemoveNumberValue("GrappleMode");
	end
end