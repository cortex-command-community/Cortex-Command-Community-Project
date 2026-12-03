function LowerGravityScript:StartScript()
	self.multiplier = 0.5;

	local activity = ActivityMan:GetActivity();

	-- Saved numbers can't be removed, and loading an unsaved one gives 0, so 0 stands for unmarked.
	if activity:LoadNumber("LowerGravityScript") ~= 1 then
		local globalAcc = SceneMan.Scene.GlobalAcc;
		SceneMan.Scene.GlobalAcc = Vector(globalAcc.X, globalAcc.Y * self.multiplier);
		activity:SaveNumber("LowerGravityScript", 1);
		activity:SaveNumber("LowerGravityScript_globalAccYProportionIncrease", self.multiplier - 1);
	end
end

function LowerGravityScript:EndScript()
	local activity = ActivityMan:GetActivity();

	if activity:LoadNumber("LowerGravityScript") == 1 then
		local globalAcc = SceneMan.Scene.GlobalAcc;
		SceneMan.Scene.GlobalAcc = Vector(globalAcc.X, globalAcc.Y / (activity:LoadNumber("LowerGravityScript_globalAccYProportionIncrease") + 1));
		activity:SaveNumber("LowerGravityScript", 0);
	end
end
