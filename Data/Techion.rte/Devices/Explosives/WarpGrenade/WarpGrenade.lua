function Create(self)
	self.fuzeDelay = 4000;
	self.fuzeDecreaseIncrement = 50;
end

function OnAttach(self, parent)
	if not self.fuze then
		self.guideRadius = self:GetRootParent().Radius;
	end
end

function Update(self)
	--A deleted MO's memory goes to the next MO of its class, so the holder is kept by UniqueID and found again here.
	local warpHolder = self.holderID and MovableMan:FindObjectByUniqueID(self.holderID);
	warpHolder = warpHolder and _G["To" .. warpHolder.ClassName](warpHolder);
	if self.fuze then
		--Trail effect
		local part = CreateMOPixel("Warp Flicker");
		part.Pos = self.Pos;
		part.Vel = self.Vel;
		part.Lifetime = 10;
		MovableMan:AddParticle(part);
		--Diminish fuze length on impact
		if self.TravelImpulse:MagnitudeIsGreaterThan(1) then
			self.fuzeDelay = self.fuzeDelay - self.TravelImpulse.Magnitude * self.fuzeDecreaseIncrement;
		end
		if self.fuze:IsPastSimMS(self.fuzeDelay) then

			local effect = CreateMOSRotating("Warp Grenade Effect", "Techion.rte");
			effect.Pos = self.Pos;
			MovableMan:AddParticle(effect);
			effect:GibThis();

			if MovableMan:IsActor(warpHolder) then

				local effect = CreateMOSRotating("Warp Grenade Effect", "Techion.rte");
				effect.Pos = warpHolder.Pos;
				MovableMan:AddParticle(effect);
				effect:GibThis();

				warpHolder.Pos = self.Pos + Vector(0, -warpHolder.Radius * 0.5);
				warpHolder:FlashWhite(200);
				--Telefrag! Kill actors if you teleport directly on top of them
				for actor in MovableMan.Actors do
					if actor.Team ~= warpHolder.Team then
						local dist = SceneMan:ShortestDistance(warpHolder.Pos, actor.Pos, SceneMan.SceneWrapsX);
						if dist:MagnitudeIsLessThan(5 + (warpHolder.Radius * 0.5)) then
							if (warpHolder.Mass * 2) > actor.Mass then
								warpHolder.Vel = warpHolder.Vel + Vector(dist.X, dist.Y):SetMagnitude(1) + Vector(0, -1);
								actor:GibThis();
							else
								warpHolder:GibThis();
							end
						end
					end
				end

				local parent = self:GetParent();
				if parent then
					parent:RemoveAttachable(self, true, true);
				end

				if not warpHolder:HasObject(self.PresetName) then
					warpHolder:AddInventoryItem(CreateTDExplosive(self.PresetName));
				end

				self.ToDelete = true;
			else
				self:GibThis();
			end
		elseif self.ToDelete then
			if MovableMan:IsActor(warpHolder) then
				local effect = CreateMOSRotating("Warp Grenade Effect", "Techion.rte");
				effect.Pos = warpHolder.Pos;
				MovableMan:AddParticle(effect);
				effect:GibThis();

				warpHolder.ToDelete = true;
			end
		end
	elseif self:IsActivated() then
		--Get the holder
		if warpHolder == nil or warpHolder.ID == rte.NoMOID then
			local newHolder = self:GetRootParent();
			if MovableMan:IsActor(newHolder) then
				warpHolder = ToActor(newHolder);
				self.holderID = warpHolder and warpHolder.UniqueID;
			end
		end
		
		self.fuze = Timer();
	end
end