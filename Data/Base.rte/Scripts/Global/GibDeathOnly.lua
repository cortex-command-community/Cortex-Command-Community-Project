function GibDeathOnlyScript:StartScript()
	for actor in MovableMan.Actors do
		self:CheckActorAndContents(actor, false);
	end

	for actor in MovableMan.AddedActors do
		self:CheckActorAndContents(actor, false);
	end
end

function GibDeathOnlyScript:EndScript()
	for actor in MovableMan.Actors do
		self:CheckActorAndContents(actor, true);
	end

	for actor in MovableMan.AddedActors do
		self:CheckActorAndContents(actor, true);
	end
end

function GibDeathOnlyScript:UpdateScript()
	for actor in MovableMan.Actors do
		-- Only heal doors if the door itself is still there, otherwise door engine won't explode
		if actor.Health > 0 and not (IsADoor(actor) and not ToADoor(actor).Door) then
			actor.Health = actor.MaxHealth;
		end
	end

	for actor in MovableMan.AddedActors do
		self:CheckActorAndContents(actor, false);
	end
end

function GibDeathOnlyScript:CheckActorAndContents(actor, reverse)
	self:NullifyDamage(actor, reverse);

	for item in actor.Inventory do
		if IsActor(item) then
			self:CheckActorAndContents(ToActor(item), reverse);
		end
	end
end

function GibDeathOnlyScript:NullifyDamage(mosRotating, reverse)
	if mosRotating:NumberValueExists("GibDeathOnlyScript") == reverse then
		if not reverse then
			mosRotating:SetNumberValue("GibDeathOnlyScript", 1);
			mosRotating:SetNumberValue("GibDeathOnlyScript_originalDamageMultiplier", mosRotating.DamageMultiplier);
			mosRotating.DamageMultiplier = 0;
		else
			mosRotating.DamageMultiplier = mosRotating:GetNumberValue("GibDeathOnlyScript_originalDamageMultiplier");
			mosRotating:RemoveNumberValue("GibDeathOnlyScript");
			mosRotating:RemoveNumberValue("GibDeathOnlyScript_originalDamageMultiplier");
		end
	end

	for attachable in mosRotating.Attachables do
		if not IsHeldDevice(attachable) then
			self:NullifyDamage(attachable, reverse);
		end
	end
end
