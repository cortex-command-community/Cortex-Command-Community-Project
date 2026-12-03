function BulkyDropshipsScript:StartScript()
	self.multiplier = 0.35;

	for actor in MovableMan.Actors do
		if IsACDropShip(actor) then
			self:MakeBulky(ToACDropShip(actor), false);
		end
	end

	for actor in MovableMan.AddedActors do
		if IsACDropShip(actor) then
			self:MakeBulky(ToACDropShip(actor), false);
		end
	end
end

function BulkyDropshipsScript:EndScript()
	for actor in MovableMan.Actors do
		if IsACDropShip(actor) then
			self:MakeBulky(ToACDropShip(actor), true);
		end
	end

	for actor in MovableMan.AddedActors do
		if IsACDropShip(actor) then
			self:MakeBulky(ToACDropShip(actor), true);
		end
	end
end

function BulkyDropshipsScript:UpdateScript()
	for actor in MovableMan.AddedActors do
		if IsACDropShip(actor) then
			self:MakeBulky(ToACDropShip(actor), false);
		end
	end
end

function BulkyDropshipsScript:MakeBulky(dropship, reverse)
	if dropship:NumberValueExists("BulkyDropshipsScript") ~= reverse then
		return;
	end

	if not reverse then
		local hatchDelay = dropship.HatchDelay;
		dropship.MaxEngineAngle = dropship.MaxEngineAngle * self.multiplier;
		dropship.LateralControlSpeed = dropship.LateralControlSpeed * self.multiplier;
		dropship.HatchDelay = hatchDelay / self.multiplier;
		dropship:SetNumberValue("BulkyDropshipsScript", 1);
		dropship:SetNumberValue("BulkyDropshipsScript_controlProportionIncrease", self.multiplier - 1);
		dropship:SetNumberValue("BulkyDropshipsScript_hatchDelayIncrease", dropship.HatchDelay - hatchDelay);
	else
		local controlFactor = 1 / (dropship:GetNumberValue("BulkyDropshipsScript_controlProportionIncrease") + 1);
		dropship.MaxEngineAngle = dropship.MaxEngineAngle * controlFactor;
		dropship.LateralControlSpeed = dropship.LateralControlSpeed * controlFactor;
		dropship.HatchDelay = dropship.HatchDelay - dropship:GetNumberValue("BulkyDropshipsScript_hatchDelayIncrease");
		dropship:RemoveNumberValue("BulkyDropshipsScript");
		dropship:RemoveNumberValue("BulkyDropshipsScript_controlProportionIncrease");
		dropship:RemoveNumberValue("BulkyDropshipsScript_hatchDelayIncrease");
	end
end
