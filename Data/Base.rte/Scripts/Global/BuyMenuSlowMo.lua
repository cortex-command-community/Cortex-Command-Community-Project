function BuyMenuSlowMoScript:StartScript()
	self.slowTimeScale = 0.1;
	self.slowDeltaTimeMultiplier = 0.05;
	self.originalTimeScale = TimerMan.TimeScale;
	self.originalDeltaTimeSecs = TimerMan.DeltaTimeSecs;
	self.isSlowMotion = false;
end

function BuyMenuSlowMoScript:EndScript()
	self:SetSlowMotion(false);
end

function BuyMenuSlowMoScript:UpdateScript()
	self:SetSlowMotion(ToGameActivity(ActivityMan:GetActivity()):IsBuyGUIVisible(-1));
end

function BuyMenuSlowMoScript:SetSlowMotion(isSlowMotion)
	if isSlowMotion == self.isSlowMotion then
		return;
	end

	self.isSlowMotion = isSlowMotion;

	if isSlowMotion then
		TimerMan.DeltaTimeSecs = self.originalDeltaTimeSecs * self.slowDeltaTimeMultiplier;
		TimerMan.TimeScale = self.slowTimeScale;
	else
		TimerMan.DeltaTimeSecs = self.originalDeltaTimeSecs;
		TimerMan.TimeScale = self.originalTimeScale;
	end
end
