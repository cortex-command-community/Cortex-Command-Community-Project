function DisableDeliveryPassengersEnforcementScript:StartScript()
	self:SetPassengersConstraintEnforced(false);
end

function DisableDeliveryPassengersEnforcementScript:EndScript()
	self:SetPassengersConstraintEnforced(true);
end

function DisableDeliveryPassengersEnforcementScript:SetPassengersConstraintEnforced(enforced)
	local activity = ToGameActivity(ActivityMan:GetActivity());

	for player = Activity.PLAYER_1, Activity.MAXPLAYERCOUNT - 1 do
		local buyMenu = activity:GetBuyGUI(player);

		if buyMenu then
			buyMenu.EnforceMaxPassengersConstraint = enforced;
		end
	end
end
