function FragileUnitsScript:StartScript()
	self.maxHealth = 1000;

	for actor in MovableMan.Actors do
		self:CheckActorAndContents(actor, false);
	end

	for actor in MovableMan.AddedActors do
		self:CheckActorAndContents(actor, false);
	end
end

function FragileUnitsScript:EndScript()
	for actor in MovableMan.Actors do
		self:CheckActorAndContents(actor, true);
	end

	for actor in MovableMan.AddedActors do
		self:CheckActorAndContents(actor, true);
	end
end

function FragileUnitsScript:UpdateScript()
	for actor in MovableMan.AddedActors do
		self:CheckActorAndContents(actor, false);
	end
end

function FragileUnitsScript:CheckActorAndContents(actor, reverse)
	if IsAHuman(actor) or IsACrab(actor) then
		self:MakeFragile(actor, reverse);
	end

	for item in actor.Inventory do
		if IsActor(item) then
			self:CheckActorAndContents(ToActor(item), reverse);
		end
	end
end

function FragileUnitsScript:MakeFragile(actor, reverse)
	if actor:NumberValueExists("FragileUnitsScript") ~= reverse then
		return;
	end

	if not reverse then
		actor:SetNumberValue("FragileUnitsScript", 1);
		actor:SetNumberValue("FragileUnitsScript_originalMaxHealth", actor.MaxHealth);
		actor:SetNumberValue("FragileUnitsScript_originalGibWoundLimit", actor.GibWoundLimit);
		actor.Health = actor.Health / actor.MaxHealth * self.maxHealth;
		actor.MaxHealth = self.maxHealth;
		actor.GibWoundLimit = 1;
	else
		local originalMaxHealth = actor:GetNumberValue("FragileUnitsScript_originalMaxHealth");
		actor.Health = actor.Health / actor.MaxHealth * originalMaxHealth;
		actor.MaxHealth = originalMaxHealth;
		actor.GibWoundLimit = actor:GetNumberValue("FragileUnitsScript_originalGibWoundLimit");
		actor:RemoveNumberValue("FragileUnitsScript");
		actor:RemoveNumberValue("FragileUnitsScript_originalMaxHealth");
		actor:RemoveNumberValue("FragileUnitsScript_originalGibWoundLimit");
	end

	for attachable in actor.Attachables do
		self:MakeAttachableFragile(attachable, reverse);
	end
end

function FragileUnitsScript:MakeAttachableFragile(attachable, reverse)
	if attachable:NumberValueExists("FragileUnitsScript") ~= reverse then
		return;
	end

	if not reverse then
		attachable:SetNumberValue("FragileUnitsScript", 1);
		attachable:SetNumberValue("FragileUnitsScript_originalGibWoundLimit", attachable.GibWoundLimit);
		attachable:SetNumberValue("FragileUnitsScript_originalJointStrength", attachable.JointStrength);
		attachable.GibWoundLimit = 1;

		if not IsAEmitter(attachable) and not IsArm(attachable) and not IsTurret(attachable) then
			attachable.JointStrength = 1;
		end
	else
		attachable.GibWoundLimit = attachable:GetNumberValue("FragileUnitsScript_originalGibWoundLimit");
		attachable.JointStrength = attachable:GetNumberValue("FragileUnitsScript_originalJointStrength");
		attachable:RemoveNumberValue("FragileUnitsScript");
		attachable:RemoveNumberValue("FragileUnitsScript_originalGibWoundLimit");
		attachable:RemoveNumberValue("FragileUnitsScript_originalJointStrength");
	end
end
