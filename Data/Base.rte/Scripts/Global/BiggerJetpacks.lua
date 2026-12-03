function BiggerJetpacksScript:StartScript()
	self.multiplier = 2;
	self.bonus = 100;

	for actor in MovableMan.Actors do
		self:CheckActorAndContents(actor, false);
	end

	for actor in MovableMan.AddedActors do
		self:CheckActorAndContents(actor, false);
	end
end

function BiggerJetpacksScript:EndScript()
	for actor in MovableMan.Actors do
		self:CheckActorAndContents(actor, true);
	end

	for actor in MovableMan.AddedActors do
		self:CheckActorAndContents(actor, true);
	end
end

function BiggerJetpacksScript:UpdateScript()
	for actor in MovableMan.AddedActors do
		self:CheckActorAndContents(actor, false);
	end
end

function BiggerJetpacksScript:CheckActorAndContents(actor, reverse)
	local walker = IsAHuman(actor) and ToAHuman(actor) or IsACrab(actor) and ToACrab(actor) or nil;

	if walker and walker.Jetpack then
		self:BuffJetpack(walker.Jetpack, reverse);
	end

	for item in actor.Inventory do
		if IsActor(item) then
			self:CheckActorAndContents(ToActor(item), reverse);
		end
	end
end

function BiggerJetpacksScript:BuffJetpack(jetpack, reverse)
	if jetpack:NumberValueExists("BiggerJetpacksScript") ~= reverse then
		return;
	end

	if not reverse then
		local jetTimeTotalIncrease = jetpack.JetTimeTotal * (self.multiplier - 1) + self.bonus;
		jetpack.JetTimeTotal = jetpack.JetTimeTotal + jetTimeTotalIncrease;
		jetpack:SetNumberValue("BiggerJetpacksScript", 1);
		jetpack:SetNumberValue("BiggerJetpacksScript_jetTimeTotalIncrease", jetTimeTotalIncrease);
	else
		jetpack.JetTimeTotal = jetpack.JetTimeTotal - jetpack:GetNumberValue("BiggerJetpacksScript_jetTimeTotalIncrease");
		jetpack:RemoveNumberValue("BiggerJetpacksScript");
		jetpack:RemoveNumberValue("BiggerJetpacksScript_jetTimeTotalIncrease");
	end
end
