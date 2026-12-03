function FriendlyCollisionsScript:StartScript()
	for actor in MovableMan.Actors do
		self:CheckActorAndContents(actor, false);
	end

	for actor in MovableMan.AddedActors do
		self:CheckActorAndContents(actor, false);
	end
end

function FriendlyCollisionsScript:EndScript()
	for actor in MovableMan.Actors do
		self:CheckActorAndContents(actor, true);
	end

	for actor in MovableMan.AddedActors do
		self:CheckActorAndContents(actor, true);
	end
end

function FriendlyCollisionsScript:UpdateScript()
	for actor in MovableMan.AddedActors do
		self:CheckActorAndContents(actor, false);
	end
end

function FriendlyCollisionsScript:CheckActorAndContents(actor, reverse)
	self:EnableTeamHits(actor, reverse);

	for item in actor.Inventory do
		if IsActor(item) then
			self:CheckActorAndContents(ToActor(item), reverse);
		end
	end
end

function FriendlyCollisionsScript:EnableTeamHits(actor, reverse)
	if actor:NumberValueExists("FriendlyCollisionsScript") ~= reverse then
		return;
	end

	if not reverse then
		actor:SetNumberValue("FriendlyCollisionsScript", 1);
		actor:SetNumberValue("FriendlyCollisionsScript_wasIgnoresTeamHits", actor.IgnoresTeamHits and 1 or -1);
		actor.IgnoresTeamHits = false;
	else
		actor.IgnoresTeamHits = actor:GetNumberValue("FriendlyCollisionsScript_wasIgnoresTeamHits") == 1;
		actor:RemoveNumberValue("FriendlyCollisionsScript");
		actor:RemoveNumberValue("FriendlyCollisionsScript_wasIgnoresTeamHits");
	end
end
