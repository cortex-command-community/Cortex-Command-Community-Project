function AllUnitsAreBrainsScript:StartScript()
	for actor in MovableMan.Actors do
		self:CheckActorAndContents(actor, false);
	end

	for actor in MovableMan.AddedActors do
		self:CheckActorAndContents(actor, false);
	end
end

function AllUnitsAreBrainsScript:EndScript()
	for actor in MovableMan.Actors do
		self:CheckActorAndContents(actor, true);
	end

	for actor in MovableMan.AddedActors do
		self:CheckActorAndContents(actor, true);
	end
end

function AllUnitsAreBrainsScript:UpdateScript()
	for actor in MovableMan.AddedActors do
		self:CheckActorAndContents(actor, false);
	end
end

function AllUnitsAreBrainsScript:CheckActorAndContents(actor, reverse)
	if IsAHuman(actor) or IsACrab(actor) then
		self:MarkBrain(actor, reverse);
	end

	for item in actor.Inventory do
		if IsActor(item) then
			self:CheckActorAndContents(ToActor(item), reverse);
		end
	end
end

function AllUnitsAreBrainsScript:MarkBrain(actor, reverse)
	if not reverse then
		if not actor:IsInGroup("Brains") then
			actor:AddToGroup("Brains");
			actor:SetNumberValue("AllUnitsAreBrainsScript", 1);
		end
	elseif actor:NumberValueExists("AllUnitsAreBrainsScript") then
		actor:RemoveFromGroup("Brains");
		actor:RemoveNumberValue("AllUnitsAreBrainsScript");
	end
end
