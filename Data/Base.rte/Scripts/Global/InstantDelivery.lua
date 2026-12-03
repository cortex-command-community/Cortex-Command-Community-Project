function InstantDeliveryScript:StartScript()
	local activity = ToGameActivity(ActivityMan:GetActivity());

	-- Saved numbers can't be removed, and loading an unsaved one gives 0, so 0 stands for unmarked.
	if activity:LoadNumber("InstantDeliveryScript") ~= 1 then
		activity:SaveNumber("InstantDeliveryScript", 1);
		activity:SaveNumber("InstantDeliveryScript_originalDeliveryDelay", activity.DeliveryDelay);
		activity.DeliveryDelay = 1;
	end
end

function InstantDeliveryScript:EndScript()
	local activity = ToGameActivity(ActivityMan:GetActivity());

	if activity:LoadNumber("InstantDeliveryScript") == 1 then
		activity.DeliveryDelay = activity:LoadNumber("InstantDeliveryScript_originalDeliveryDelay");
		activity:SaveNumber("InstantDeliveryScript", 0);
	end
end
