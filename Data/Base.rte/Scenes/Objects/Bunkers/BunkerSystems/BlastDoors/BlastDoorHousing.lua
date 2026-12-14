function Create(self)
	self.lastFrame = 0;
end

function ThreadedUpdate(self)
	--The door is looked up each frame rather than kept, as this part can outlive it when the door is destroyed.
	local doorParent = self:GetRootParent();
	if IsADoor(doorParent) then
		doorParent = ToADoor(doorParent);
		-- handle frame wrapping
		if doorParent:GetDoorState() == ADoor.OPENING then
			if self.lastFrame == doorParent.FrameCount - 1 and doorParent.Frame == 0 then
				self.lastFrame = -1;
			end
		else
			if self.lastFrame == 0 and doorParent.Frame == doorParent.FrameCount - 1 then
				self.lastFrame = doorParent.FrameCount;
			end			
		end	
	
		-- if our parent increased a frame, increase a frame, if our parent decreased, etc etc...
		self.Frame = (doorParent.Frame - self.lastFrame < 0 and self.Frame - 1 or doorParent.Frame - self.lastFrame > 0 and self.Frame + 1 or self.Frame) % self.FrameCount;
		self.lastFrame = doorParent.Frame ~= self.lastFrame and doorParent.Frame or self.lastFrame;
	end
end