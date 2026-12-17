--Self-healing script complete with animations, for AHuman use only
function Create(self)
	self.baseHealDelay = 500;
	self.woundDamageReturnRate = 0.5;
	self.PieMenu:AddPieSlice(CreatePieSlice("Self Heal"), self);
	self.healCrossParticle = CreateMOSParticle("Particle Heal Effect", "Base.rte");
end

function Update(self)
	local controller = self:GetController();
	if self.healing then
		--A deleted MO's memory goes to the next MO of its class, so the part and its wound are kept by UniqueID and found again here.
		local part = MovableMan:FindObjectByUniqueID(self.healing.partID);
		local wound = self.healing.woundID and MovableMan:FindObjectByUniqueID(self.healing.woundID);
		if part and wound and part:GetRootParent().UniqueID == self.UniqueID then
			part = ToMOSRotating(part);
			wound = ToAEmitter(wound);
			if self.healing.timer:IsPastSimMS(self.healing.delay) then
				self.healing.timer:Reset();
				self.Health = math.min(self.Health + wound.BurstDamage * math.max(0, part.DamageMultiplier) * self.woundDamageReturnRate, self.MaxHealth);
				wound.ToDelete = true;
				self.healing.woundID = nil;
				for nextWound in part.Wounds do
					if not nextWound.ToDelete then
						self.healing.woundID = nextWound.UniqueID;
						self.healing.delay = self.baseHealDelay * math.sqrt(nextWound.Radius);
					end
				end
				local cross = self.healCrossParticle:Clone();
				--Not placed by AboveHUDPos, since that goes by how the HUD was last drawn, which can't be allowed to change the simulation
				cross.Pos = self.Pos + Vector(0, -self.Height * 0.5 - 2);
				MovableMan:AddParticle(cross);
			else
				local timerRatio = self.healing.timer.ElapsedSimTimeMS/self.healing.delay;
				local arms = {self.FGArm, self.BGArm};
				if self.Head and part.ID == self.Head.ID then
					self.Head.RotAngle = self.RotAngle - 0.5 * self.FlipFactor * math.sin(timerRatio * math.pi);
				end
				for _, arm in pairs(arms) do
					if arm then
						if part.ID ~= arm.ID then
							local offset = SceneMan:ShortestDistance(arm.JointPos, wound.Pos, SceneMan.SceneWrapsX) + Vector(-math.max(wound.Radius - 2, 1), 0):RadRotate(math.pi * 2 * timerRatio);
							arm.HandPos = arm.JointPos + Vector(offset.X, offset.Y):SetMagnitude(math.min(offset.Magnitude, arm.MaxLength));
						else
							arm.HandPos = arm.JointPos + Vector(arm.MaxLength * (0.5 + math.sin(timerRatio * math.pi) * 0.5) * self.FlipFactor, 0):RadRotate(self.RotAngle);
						end
					end
				end
				wound.Scale = math.min(wound.Scale, wound.Scale * (1 - timerRatio));
			end
		else	
			self.healing = nil;
		end
		if self.EquippedItem or self.EquippedBGItem or controller:IsState(Controller.BODY_JUMP) or (self.FGArm or self.BGArm) == nil then
			self.healing = nil;
			self:RemoveNumberValue("SelfHeal");
		else
			for state = 1, 15 do
				controller:SetState(state, false);
			end
			controller:SetState(Controller.BODY_PRONE, true);
		end
	elseif self:NumberValueExists("SelfHeal") then
		self.healing = {};
		local priority = self:GetWoundCount(false, false, false) * self.DamageMultiplier;
		local healingWound;
		self.healing.partID = self.UniqueID;
		for wound in self.Wounds do
			healingWound = wound;
		end
		for attachable in self.Attachables do
			if attachable.DamageMultiplier > 0 then
				local woundCount = attachable:GetWoundCount(false, false, false) * attachable.DamageMultiplier;
				if woundCount > priority then
					priority = woundCount;
					self.healing.partID = attachable.UniqueID;
					for wound in attachable.Wounds do
						healingWound = wound;
						break;
					end
				end
				--Find damage-transferring sub-attachables as well
				for attAttachable in attachable.Attachables do
					if attAttachable.DamageMultiplier > 0 then
						local woundCount = attAttachable:GetWoundCount(false, false, false) * attAttachable.DamageMultiplier;
						if woundCount > priority then
							priority = woundCount * attachable.DamageMultiplier;
							self.healing.partID = attAttachable.UniqueID;
							for wound in attAttachable.Wounds do
								healingWound = wound;
								break;
							end
						end
					end
				end
			end
		end
		if healingWound then
			self.healing.woundID = healingWound.UniqueID;
			self.healing.timer = Timer();
			self.healing.delay = self.baseHealDelay * math.sqrt(healingWound.Radius);
			self:UnequipArms();
		else
			self.healing = nil;
			controller:SetState(Controller.WEAPON_CHANGE_PREV, true);
			self:RemoveNumberValue("SelfHeal");
		end
	end
end

function WhilePieMenuOpen(self, openedPieMenu)
	openedPieMenu:GetFirstPieSliceByPresetName("Self Heal").Enabled = self.WoundCount > 0 and (self.FGArm or self.BGArm) ~= nil;
end

function SelfHeal(pieMenuOwner, pieMenu, pieSlice)
	if pieMenuOwner and IsAHuman(pieMenuOwner) then 
		pieMenuOwner = ToAHuman(pieMenuOwner);
		if pieMenuOwner.WoundCount > 0 and (pieMenuOwner.FGArm or pieMenuOwner.BGArm) ~= nil then
			pieMenuOwner:SetNumberValue("SelfHeal", 1);
		else
			local errorSound = CreateSoundContainer("Error", "Base.rte");
			errorSound:Play(pieMenuOwner.Pos, pieMenuOwner:GetController().Player);
		end
	end
end