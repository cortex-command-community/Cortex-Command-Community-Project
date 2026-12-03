function ToughCraftScript:StartScript()
	self.multiplier = 4;

	for actor in MovableMan.Actors do
		if IsACraft(actor) then
			self:Toughen(actor, false);
		end
	end

	for actor in MovableMan.AddedActors do
		if IsACraft(actor) then
			self:Toughen(actor, false);
		end
	end
end

function ToughCraftScript:EndScript()
	for actor in MovableMan.Actors do
		if IsACraft(actor) then
			self:Toughen(actor, true);
		end
	end

	for actor in MovableMan.AddedActors do
		if IsACraft(actor) then
			self:Toughen(actor, true);
		end
	end
end

function ToughCraftScript:UpdateScript()
	for actor in MovableMan.AddedActors do
		if IsACraft(actor) then
			self:Toughen(actor, false);
		end
	end
end

function ToughCraftScript:Toughen(mosRotating, reverse)
	if mosRotating:NumberValueExists("ToughCraftScript") == reverse then
		local factor;

		if not reverse then
			factor = self.multiplier;
			mosRotating:SetNumberValue("ToughCraftScript", 1);
			mosRotating:SetNumberValue("ToughCraftScript_durabilityProportionIncrease", factor - 1);
		else
			factor = 1 / (mosRotating:GetNumberValue("ToughCraftScript_durabilityProportionIncrease") + 1);
			mosRotating:RemoveNumberValue("ToughCraftScript");
			mosRotating:RemoveNumberValue("ToughCraftScript_durabilityProportionIncrease");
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
