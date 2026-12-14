function Create(self)
	self.updateTimer = Timer();
	self.healTimer = Timer();
	self.detectionRange = 40;
end

function Update(self)
	--A deleted object's memory goes to the next object of its class, so the craft is found again by its UniqueID instead of kept.
	local craft = self.craftID and MovableMan:FindObjectByUniqueID(self.craftID);
	craft = craft and IsACraft(craft) and ToACraft(craft) or nil;
	--Settle into terrain instead of gibbing
	if self.WoundCount > (self.GibWoundLimit * 0.9) then
		self.ToSettle = true;
	end

	if craft and IsActor(craft) and (craft.AIMode == Actor.AIMODE_STAY or craft.AIMode == Actor.AIMODE_DELIVER) then
		--Disable collisions with the ship
		craft:SetWhichMOToNotHit(self, 100);
		--Pin the ship and pull it nicely into the docking unit.
		local dist = SceneMan:ShortestDistance(craft.Pos, self.Pos + Vector(0, -craft.Radius * 0.5), SceneMan.SceneWrapsX);
		craft.Vel = craft.Vel * 0.9 + dist/(3 + craft.Vel.Magnitude);
		craft.AngularVel = craft.AngularVel * 0.9 - craft.RotAngle * 3;

		if craft.Status < Actor.DYING then
			craft.Status = Actor.UNSTABLE;	--Deactivated
		end

		--Heal the craft
		if self.healTimer:IsPastSimMS(craft.Mass) then
			self.healTimer:Reset();
			if craft.WoundCount > 0 then
				craft:RemoveWounds(1);
			elseif craft.Health < craft.MaxHealth then
				craft.Health = math.min(craft.Health + 1, craft.MaxHealth);
			end
		end
	elseif self.updateTimer:IsPastSimMS(200) then
		self.craftID = nil;
		for actor in MovableMan.Actors do
			--See if a live rocket is within 40 pixel range of the docking unit and if it has the AI mode set to "Stay".
			if (actor.ClassName == "ACRocket") and (actor.AIMode == Actor.AIMODE_STAY or actor.AIMode == Actor.AIMODE_DELIVER) and actor.Health > 0 and (math.abs(actor.Pos.X - self.Pos.X) < self.detectionRange) and (math.abs(actor.Pos.Y - self.Pos.Y) < self.detectionRange) then
				self.craftID = actor.UniqueID;
			end
		end
		
		self.updateTimer:Reset();
	end
end