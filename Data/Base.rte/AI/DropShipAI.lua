require("AI/NativeDropShipAI");

function Create(self)
	self.AI = NativeDropShipAI:Create(self);
end

function ThreadedUpdateAI(self)
	self.AI:Update(self);
end

function SyncedUpdate(self)
	if self.AI.scuttlePending then
		self.AI.scuttlePending = nil;
		self:GibThis();
	end
end
