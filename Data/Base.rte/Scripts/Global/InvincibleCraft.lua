function InvincibleCraftScript:StartScript()
	self.impulseMultiplier = 2;
	self.jointStrength = 1000000;

	for actor in MovableMan.Actors do
		if IsACraft(actor) then
			self:MakeInvincible(ToACraft(actor), false);
		end
	end

	for actor in MovableMan.AddedActors do
		if IsACraft(actor) then
			self:MakeInvincible(ToACraft(actor), false);
		end
	end
end

function InvincibleCraftScript:EndScript()
	for actor in MovableMan.Actors do
		if IsACraft(actor) then
			self:MakeInvincible(ToACraft(actor), true);
		end
	end

	for actor in MovableMan.AddedActors do
		if IsACraft(actor) then
			self:MakeInvincible(ToACraft(actor), true);
		end
	end
end

function InvincibleCraftScript:UpdateScript()
	for actor in MovableMan.AddedActors do
		if IsACraft(actor) then
			self:MakeInvincible(ToACraft(actor), false);
		end
	end
end

function InvincibleCraftScript:MakeInvincible(craft, reverse)
	if craft:NumberValueExists("InvincibleCraftScript") == reverse then
		local impulseFactor;

		if not reverse then
			impulseFactor = self.impulseMultiplier;
			craft:SetNumberValue("InvincibleCraftScript", 1);
			craft:SetNumberValue("InvincibleCraftScript_impulseProportionIncrease", impulseFactor - 1);
		else
			impulseFactor = 1 / (craft:GetNumberValue("InvincibleCraftScript_impulseProportionIncrease") + 1);
			craft:RemoveNumberValue("InvincibleCraftScript");
			craft:RemoveNumberValue("InvincibleCraftScript_impulseProportionIncrease");
		end

		craft.GibImpulseLimit = craft.GibImpulseLimit * impulseFactor;
		craft.ImpulseDamageThreshold = craft.ImpulseDamageThreshold * impulseFactor;
	end

	self:MakeUnhittable(craft, reverse);
end

function InvincibleCraftScript:MakeUnhittable(mosRotating, reverse)
	if mosRotating:NumberValueExists("InvincibleCraftScript_wasHitsMOs") == reverse then
		if not reverse then
			mosRotating:SetNumberValue("InvincibleCraftScript_wasHitsMOs", mosRotating.HitsMOs and 1 or -1);
			mosRotating:SetNumberValue("InvincibleCraftScript_wasGetsHitByMOs", mosRotating.GetsHitByMOs and 1 or -1);
			mosRotating.HitsMOs = false;
			mosRotating.GetsHitByMOs = false;

			if IsAttachable(mosRotating) then
				local attachable = ToAttachable(mosRotating);
				attachable:SetNumberValue("InvincibleCraftScript_originalJointStrength", attachable.JointStrength);
				attachable.JointStrength = self.jointStrength;
			end
		else
			mosRotating.HitsMOs = mosRotating:GetNumberValue("InvincibleCraftScript_wasHitsMOs") == 1;
			mosRotating.GetsHitByMOs = mosRotating:GetNumberValue("InvincibleCraftScript_wasGetsHitByMOs") == 1;
			mosRotating:RemoveNumberValue("InvincibleCraftScript_wasHitsMOs");
			mosRotating:RemoveNumberValue("InvincibleCraftScript_wasGetsHitByMOs");

			if IsAttachable(mosRotating) then
				local attachable = ToAttachable(mosRotating);
				attachable.JointStrength = attachable:GetNumberValue("InvincibleCraftScript_originalJointStrength");
				attachable:RemoveNumberValue("InvincibleCraftScript_originalJointStrength");
			end
		end
	end

	for attachable in mosRotating.Attachables do
		if not IsHeldDevice(attachable) then
			self:MakeUnhittable(attachable, reverse);
		end
	end
end
