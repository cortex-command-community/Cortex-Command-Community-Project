function Create(self)
	-- saving and loading can mess this up, so handle it:
	
	self.pinPos = Vector(self.Pos.X, self.Pos.Y);
	
	if self:NumberValueExists("ThundererPinPosX") then
		self.pinPos.X = self:GetNumberValue("ThundererPinPosX");
		self.pinPos.Y = self:GetNumberValue("ThundererPinPosY");
	else
		self:SetNumberValue("ThundererPinPosX", self.pinPos.X);
		self:SetNumberValue("ThundererPinPosY", self.pinPos.Y);
	end

	self.AIMode = Actor.AIMODE_SENTRY;
	
	for att in self.Attachables do
		att.ForcedHFlip = self.ForcedHFlip;
	end
end

function ThreadedUpdate(self)
	-- keep anything from moving us
	self.Pos = self.pinPos;
	
	if not self.Turret or not self.Turret.MountedDevice then
		self.thundererBaseGibThisPending = true;
		self:RequestSyncedUpdate();
	end
end

function SyncedUpdate(self)
	--Gibbing makes and removes objects, so it can't happen while other threads may be looking at them.
	if self.thundererBaseGibThisPending then
		self.thundererBaseGibThisPending = nil;
		self:GibThis();
	end
end
