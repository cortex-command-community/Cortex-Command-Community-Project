function FasterWalkingScript:StartScript()
	self.travelSpeedMultiplier = 1.6;
	self.pushForceMultiplier = 1.2;

	for actor in MovableMan.Actors do
		self:CheckActorAndContents(actor, false);
	end

	for actor in MovableMan.AddedActors do
		self:CheckActorAndContents(actor, false);
	end
end

function FasterWalkingScript:EndScript()
	for actor in MovableMan.Actors do
		self:CheckActorAndContents(actor, true);
	end

	for actor in MovableMan.AddedActors do
		self:CheckActorAndContents(actor, true);
	end
end

function FasterWalkingScript:UpdateScript()
	for actor in MovableMan.AddedActors do
		self:CheckActorAndContents(actor, false);
	end
end

function FasterWalkingScript:CheckActorAndContents(actor, reverse)
	if IsAHuman(actor) then
		self:BoostWalkSpeed(ToAHuman(actor), reverse);
	elseif IsACrab(actor) then
		self:BoostWalkSpeed(ToACrab(actor), reverse);
	end

	for item in actor.Inventory do
		if IsActor(item) then
			self:CheckActorAndContents(ToActor(item), reverse);
		end
	end
end

function FasterWalkingScript:BoostWalkSpeed(walker, reverse)
	if walker:NumberValueExists("FasterWalkingScript") ~= reverse then
		return;
	end

	local travelSpeedFactor;
	local pushForceFactor;

	if not reverse then
		travelSpeedFactor = self.travelSpeedMultiplier;
		pushForceFactor = self.pushForceMultiplier;
		walker:SetNumberValue("FasterWalkingScript", 1);
		walker:SetNumberValue("FasterWalkingScript_travelSpeedProportionIncrease", travelSpeedFactor - 1);
		walker:SetNumberValue("FasterWalkingScript_pushForceProportionIncrease", pushForceFactor - 1);
	else
		travelSpeedFactor = 1 / (walker:GetNumberValue("FasterWalkingScript_travelSpeedProportionIncrease") + 1);
		pushForceFactor = 1 / (walker:GetNumberValue("FasterWalkingScript_pushForceProportionIncrease") + 1);
		walker:RemoveNumberValue("FasterWalkingScript");
		walker:RemoveNumberValue("FasterWalkingScript_travelSpeedProportionIncrease");
		walker:RemoveNumberValue("FasterWalkingScript_pushForceProportionIncrease");
	end

	walker:SetLimbPathTravelSpeed(Actor.WALK, walker:GetLimbPathTravelSpeed(Actor.WALK) * travelSpeedFactor);
	walker:SetLimbPathTravelSpeed(Actor.RUN, walker:GetLimbPathTravelSpeed(Actor.RUN) * travelSpeedFactor);
	walker:SetLimbPathPushForce(Actor.WALK, walker:GetLimbPathPushForce(Actor.WALK) * pushForceFactor);
	walker:SetLimbPathPushForce(Actor.RUN, walker:GetLimbPathPushForce(Actor.RUN) * pushForceFactor);
end
