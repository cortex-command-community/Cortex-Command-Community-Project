function InstakillHeadshotsScript:StartScript()
	for actor in MovableMan.Actors do
		self:CheckActorAndContents(actor, false);
	end

	for actor in MovableMan.AddedActors do
		self:CheckActorAndContents(actor, false);
	end
end

function InstakillHeadshotsScript:EndScript()
	for actor in MovableMan.Actors do
		self:CheckActorAndContents(actor, true);
	end

	for actor in MovableMan.AddedActors do
		self:CheckActorAndContents(actor, true);
	end
end

function InstakillHeadshotsScript:UpdateScript()
	for actor in MovableMan.AddedActors do
		self:CheckActorAndContents(actor, false);
	end
end

function InstakillHeadshotsScript:CheckActorAndContents(actor, reverse)
	local head = IsAHuman(actor) and ToAHuman(actor).Head or IsACrab(actor) and ToACrab(actor).Turret or nil;

	if head then
		self:WeakenHead(head, actor.MaxHealth, reverse);
	end

	for item in actor.Inventory do
		if IsActor(item) then
			self:CheckActorAndContents(ToActor(item), reverse);
		end
	end
end

function InstakillHeadshotsScript:WeakenHead(head, damageMultiplier, reverse)
	if head:NumberValueExists("InstakillHeadshotsScript") ~= reverse then
		return;
	end

	if not reverse then
		head:SetNumberValue("InstakillHeadshotsScript", 1);
		head:SetNumberValue("InstakillHeadshotsScript_originalGibWoundLimit", head.GibWoundLimit);
		head:SetNumberValue("InstakillHeadshotsScript_originalDamageMultiplier", head.DamageMultiplier);
		head.GibWoundLimit = 1;
		head.DamageMultiplier = damageMultiplier;
	else
		head.GibWoundLimit = head:GetNumberValue("InstakillHeadshotsScript_originalGibWoundLimit");
		head.DamageMultiplier = head:GetNumberValue("InstakillHeadshotsScript_originalDamageMultiplier");
		head:RemoveNumberValue("InstakillHeadshotsScript");
		head:RemoveNumberValue("InstakillHeadshotsScript_originalGibWoundLimit");
		head:RemoveNumberValue("InstakillHeadshotsScript_originalDamageMultiplier");
	end
end
