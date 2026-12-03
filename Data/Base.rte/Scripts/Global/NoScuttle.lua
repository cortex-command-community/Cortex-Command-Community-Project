function NoScuttleScript:StartScript()
	for actor in MovableMan.Actors do
		if IsACraft(actor) then
			self:PreventScuttle(ToACraft(actor), false);
		end
	end

	for actor in MovableMan.AddedActors do
		if IsACraft(actor) then
			self:PreventScuttle(ToACraft(actor), false);
		end
	end
end

function NoScuttleScript:EndScript()
	for actor in MovableMan.Actors do
		if IsACraft(actor) then
			self:PreventScuttle(ToACraft(actor), true);
		end
	end

	for actor in MovableMan.AddedActors do
		if IsACraft(actor) then
			self:PreventScuttle(ToACraft(actor), true);
		end
	end
end

function NoScuttleScript:UpdateScript()
	for actor in MovableMan.AddedActors do
		if IsACraft(actor) then
			self:PreventScuttle(ToACraft(actor), false);
		end
	end
end

function NoScuttleScript:PreventScuttle(craft, reverse)
	if craft:NumberValueExists("NoScuttleScript") ~= reverse then
		return;
	end

	if not reverse then
		craft:SetNumberValue("NoScuttleScript", 1);
		craft:SetNumberValue("NoScuttleScript_wasScuttleOnDeath", craft.ScuttleOnDeath and 1 or -1);
		craft.ScuttleOnDeath = false;
	else
		craft.ScuttleOnDeath = craft:GetNumberValue("NoScuttleScript_wasScuttleOnDeath") == 1;
		craft:RemoveNumberValue("NoScuttleScript");
		craft:RemoveNumberValue("NoScuttleScript_wasScuttleOnDeath");
	end
end
