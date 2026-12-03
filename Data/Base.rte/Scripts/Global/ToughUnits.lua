function ToughUnitsScript:StartScript()
	self.multiplier = 2;

	for actor in MovableMan.Actors do
		self:CheckActorAndContents(actor, false);
	end

	for actor in MovableMan.AddedActors do
		self:CheckActorAndContents(actor, false);
	end
end

function ToughUnitsScript:EndScript()
	for actor in MovableMan.Actors do
		self:CheckActorAndContents(actor, true);
	end

	for actor in MovableMan.AddedActors do
		self:CheckActorAndContents(actor, true);
	end
end

function ToughUnitsScript:UpdateScript()
	for actor in MovableMan.AddedActors do
		self:CheckActorAndContents(actor, false);
	end
end

function ToughUnitsScript:CheckActorAndContents(actor, reverse)
	if IsAHuman(actor) or IsACrab(actor) then
		self:Toughen(actor, reverse);
	end

	for item in actor.Inventory do
		if IsActor(item) then
			self:CheckActorAndContents(ToActor(item), reverse);
		end
	end
end

function ToughUnitsScript:Toughen(mosRotating, reverse)
	if mosRotating:NumberValueExists("ToughUnitsScript") == reverse then
		local factor;

		if not reverse then
			factor = self.multiplier;
			mosRotating:SetNumberValue("ToughUnitsScript", 1);
			mosRotating:SetNumberValue("ToughUnitsScript_durabilityProportionIncrease", factor - 1);
		else
			factor = 1 / (mosRotating:GetNumberValue("ToughUnitsScript_durabilityProportionIncrease") + 1);
			mosRotating:RemoveNumberValue("ToughUnitsScript");
			mosRotating:RemoveNumberValue("ToughUnitsScript_durabilityProportionIncrease");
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
