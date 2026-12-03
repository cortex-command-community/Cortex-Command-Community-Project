function ToughBrainsScript:StartScript()
	self.multiplier = 3;
end

function ToughBrainsScript:EndScript()
	for actor in MovableMan.Actors do
		self:CheckActorAndContents(actor, true);
	end

	for actor in MovableMan.AddedActors do
		self:CheckActorAndContents(actor, true);
	end
end

function ToughBrainsScript:UpdateScript()
	for actor in MovableMan.Actors do
		self:CheckActorAndContents(actor, false);
	end
end

function ToughBrainsScript:CheckActorAndContents(actor, reverse)
	if reverse or actor:IsInGroup("Brains") then
		self:Toughen(actor, reverse);
	end

	for item in actor.Inventory do
		if IsActor(item) then
			self:CheckActorAndContents(ToActor(item), reverse);
		end
	end
end

function ToughBrainsScript:Toughen(mosRotating, reverse)
	if mosRotating:NumberValueExists("ToughBrainsScript") == reverse then
		local factor;

		if not reverse then
			factor = self.multiplier;
			mosRotating:SetNumberValue("ToughBrainsScript", 1);
			mosRotating:SetNumberValue("ToughBrainsScript_durabilityProportionIncrease", factor - 1);
		else
			factor = 1 / (mosRotating:GetNumberValue("ToughBrainsScript_durabilityProportionIncrease") + 1);
			mosRotating:RemoveNumberValue("ToughBrainsScript");
			mosRotating:RemoveNumberValue("ToughBrainsScript_durabilityProportionIncrease");
		end

		mosRotating.GibWoundLimit = math.floor(mosRotating.GibWoundLimit * factor + 0.5);

		if IsAttachable(mosRotating) then
			local attachable = ToAttachable(mosRotating);
			attachable.JointStrength = attachable.JointStrength * factor;
		else
			mosRotating.GibImpulseLimit = mosRotating.GibImpulseLimit * factor;
		end
	end

	for attachable in mosRotating.Attachables do
		if not IsHeldDevice(attachable) then
			self:Toughen(attachable, reverse);
		end
	end
end
