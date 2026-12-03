function DisableDeliveryMassEnforcementScript:StartScript()
	self:SetMassConstraintEnforced(false);
end

function DisableDeliveryMassEnforcementScript:EndScript()
	self:SetMassConstraintEnforced(true);
end

function DisableDeliveryMassEnforcementScript:SetMassConstraintEnforced(enforced)
	local activity = ToGameActivity(ActivityMan:GetActivity());

	for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
		local buyMenu = activity:GetBuyGUI(player);

		if buyMenu then
			buyMenu.EnforceMaxMassConstraint = enforced;
		end
	end
end
