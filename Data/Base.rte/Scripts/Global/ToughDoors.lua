function ToughDoorsScript:StartScript()
	self.multiplier = 4;

	for actor in MovableMan.Actors do
		if IsADoor(actor) then
			self:ToughenDoor(ToADoor(actor), false);
		end
	end

	for actor in MovableMan.AddedActors do
		if IsADoor(actor) then
			self:ToughenDoor(ToADoor(actor), false);
		end
	end
end

function ToughDoorsScript:EndScript()
	for actor in MovableMan.Actors do
		if IsADoor(actor) then
			self:ToughenDoor(ToADoor(actor), true);
		end
	end

	for actor in MovableMan.AddedActors do
		if IsADoor(actor) then
			self:ToughenDoor(ToADoor(actor), true);
		end
	end
end

function ToughDoorsScript:UpdateScript()
	for actor in MovableMan.AddedActors do
		if IsADoor(actor) then
			self:ToughenDoor(ToADoor(actor), false);
		end
	end
end

function ToughDoorsScript:ToughenDoor(door, reverse)
	self:Toughen(door, reverse);

	if door.Door then
		self:Toughen(door.Door, reverse);
	end
end

function ToughDoorsScript:Toughen(mosRotating, reverse)
	if mosRotating:NumberValueExists("ToughDoorsScript") ~= reverse then
		return;
	end

	local factor;

	if not reverse then
		factor = self.multiplier;
		mosRotating:SetNumberValue("ToughDoorsScript", 1);
		mosRotating:SetNumberValue("ToughDoorsScript_durabilityProportionIncrease", factor - 1);
	else
		factor = 1 / (mosRotating:GetNumberValue("ToughDoorsScript_durabilityProportionIncrease") + 1);
		mosRotating:RemoveNumberValue("ToughDoorsScript");
		mosRotating:RemoveNumberValue("ToughDoorsScript_durabilityProportionIncrease");
	end

	mosRotating.GibWoundLimit = math.floor(mosRotating.GibWoundLimit * factor + 0.5);
	mosRotating.GibImpulseLimit = mosRotating.GibImpulseLimit * factor;

	if IsAttachable(mosRotating) then
		local attachable = ToAttachable(mosRotating);
		attachable.JointStrength = attachable.JointStrength * factor;
	end
end
