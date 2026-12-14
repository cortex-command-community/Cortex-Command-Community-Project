function Create(self)
	self.lifeTimer = Timer();

	self.raylength = 150;
	self.rayPixSpace = 5;

	self.dots = math.floor(self.raylength/self.rayPixSpace);
end

function ThreadedUpdate(self)
	if self.lifeTimer:IsPastSimMS(4000) then
		self.magmaulFuelBombGibThisPending = true;
		self:RequestSyncedUpdate();
	end

	for i = 1, self.dots do
		local checkPos = self.Pos + Vector(self.Vel.X, self.Vel.Y):SetMagnitude((i/self.dots) * self.raylength);
		if SceneMan.SceneWrapsX == true then
			if checkPos.X > SceneMan.SceneWidth then
				checkPos = Vector(checkPos.X - SceneMan.SceneWidth, checkPos.Y);
			elseif checkPos.X < 0 then
				checkPos = Vector(SceneMan.SceneWidth + checkPos.X, checkPos.Y);
			end
		end
		
		local terrCheck = SceneMan:GetTerrMatter(checkPos.X, checkPos.Y);
		if terrCheck == rte.airID then
			local moCheck = SceneMan:GetMOIDPixel(checkPos.X, checkPos.Y);
			if moCheck ~= rte.NoMOID then
				local actor = MovableMan:GetMOFromID(MovableMan:GetMOFromID(moCheck).RootID);
				if actor and actor.Team ~= self.Team then
					self.magmaulFuelBombGibThisPending = true;
					self:RequestSyncedUpdate();
				end
			end
		else
			self.magmaulFuelBombGibThisPending = true;
			self:RequestSyncedUpdate();
		end
	end
end

function SyncedUpdate(self)
	--Gibbing makes and removes objects, so it can't happen while other threads may be looking at them.
	if self.magmaulFuelBombGibThisPending then
		self.magmaulFuelBombGibThisPending = nil;
		self:GibThis();
	end
end
