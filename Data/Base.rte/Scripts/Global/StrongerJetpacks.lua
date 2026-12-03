function StrongerJetpacksScript:StartScript()
	self.multiplier = 1.3;

	for actor in MovableMan.Actors do
		self:CheckActorAndContents(actor, false);
	end

	for actor in MovableMan.AddedActors do
		self:CheckActorAndContents(actor, false);
	end
end

function StrongerJetpacksScript:EndScript()
	for actor in MovableMan.Actors do
		self:CheckActorAndContents(actor, true);
	end

	for actor in MovableMan.AddedActors do
		self:CheckActorAndContents(actor, true);
	end
end

function StrongerJetpacksScript:UpdateScript()
	for actor in MovableMan.AddedActors do
		self:CheckActorAndContents(actor, false);
	end
end

function StrongerJetpacksScript:CheckActorAndContents(actor, reverse)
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

function StrongerJetpacksScript:BuffJetpack(jetpack, reverse)
	if jetpack:NumberValueExists("StrongerJetpacksScript") ~= reverse then
		return;
	end

	local emissionIndex = 0;

	if not reverse then
		jetpack:SetNumberValue("StrongerJetpacksScript", 1);
		jetpack:SetNumberValue("StrongerJetpacksScript_particlesPerMinuteProportionIncrease", self.multiplier - 1);

		for emission in jetpack.Emissions do
			local burstSize = emission.BurstSize;
			emission.ParticlesPerMinute = emission.ParticlesPerMinute * self.multiplier;
			emission.BurstSize = burstSize * self.multiplier;
			jetpack:SetNumberValue("StrongerJetpacksScript_burstSizeIncrease" .. emissionIndex, emission.BurstSize - burstSize);
			emissionIndex = emissionIndex + 1;
		end
	else
		local particlesPerMinuteFactor = 1 / (jetpack:GetNumberValue("StrongerJetpacksScript_particlesPerMinuteProportionIncrease") + 1);

		for emission in jetpack.Emissions do
			emission.ParticlesPerMinute = emission.ParticlesPerMinute * particlesPerMinuteFactor;
			emission.BurstSize = emission.BurstSize - jetpack:GetNumberValue("StrongerJetpacksScript_burstSizeIncrease" .. emissionIndex);
			jetpack:RemoveNumberValue("StrongerJetpacksScript_burstSizeIncrease" .. emissionIndex);
			emissionIndex = emissionIndex + 1;
		end

		jetpack:RemoveNumberValue("StrongerJetpacksScript");
		jetpack:RemoveNumberValue("StrongerJetpacksScript_particlesPerMinuteProportionIncrease");
	end
end
