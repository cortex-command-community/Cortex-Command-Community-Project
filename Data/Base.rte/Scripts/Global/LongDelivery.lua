function LongDeliveryScript:StartScript()
	local activity = ToGameActivity(ActivityMan:GetActivity());

	-- Saved numbers can't be removed, and loading an unsaved one gives 0, so 0 stands for unmarked.
	if activity:LoadNumber("LongDeliveryScript") ~= 1 then
		activity:SaveNumber("LongDeliveryScript", 1);
		activity:SaveNumber("LongDeliveryScript_originalDeliveryDelay", activity.DeliveryDelay);
		activity.DeliveryDelay = 10000;
	end
end

function LongDeliveryScript:EndScript()
	local activity = ToGameActivity(ActivityMan:GetActivity());

	if activity:LoadNumber("LongDeliveryScript") == 1 then
		activity.DeliveryDelay = activity:LoadNumber("LongDeliveryScript_originalDeliveryDelay");
		activity:SaveNumber("LongDeliveryScript", 0);
	end
end
