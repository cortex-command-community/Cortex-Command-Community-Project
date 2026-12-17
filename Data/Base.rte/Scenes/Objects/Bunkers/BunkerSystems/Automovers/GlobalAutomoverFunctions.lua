--A deleted MO's memory goes to the next MO of its class, so nodes are only known by UniqueID here, and what's needed of them is kept by value.
if not AutomoverData then
	AutomoverData = {};
	for team = Activity.NOTEAM, Activity.TEAM_4 do
		AutomoverData[team] = {
			energyLevel = 0,
			nodeData = {},
			nodeDataCount = 0,
			nodeChangeCount = 0,
			teleporterNodes = {},
			teleporterNodesCount = 0,
		};
	end
end

local function removeNodeData(teamAutomoverData, nodeID)
	teamAutomoverData.nodeData[nodeID] = nil;
	teamAutomoverData.nodeDataCount = teamAutomoverData.nodeDataCount - 1;

	if teamAutomoverData.teleporterNodes[nodeID] then
		teamAutomoverData.teleporterNodes[nodeID] = nil;
		teamAutomoverData.teleporterNodesCount = teamAutomoverData.teleporterNodesCount - 1;
	end
end

function Automovers_AddNode(node)
	local teamAutomoverData = AutomoverData[node.Team];
	local nodeID = node.UniqueID;

	if teamAutomoverData.nodeData[nodeID] == nil then
		local automoverDefaultNodeSize = 48;
		local width = node:NumberValueExists("ZoneWidth") and node:GetNumberValue("ZoneWidth") or automoverDefaultNodeSize;
		local height = node:NumberValueExists("ZoneHeight") and node:GetNumberValue("ZoneHeight") or automoverDefaultNodeSize;

		local overlapCheckBox = Box(Vector(node.Pos.X - width * 0.5 + 0.5, node.Pos.Y - height * 0.5), Vector(node.Pos.X + width * 0.5, node.Pos.Y + height * 0.5));
		for _, otherNodeData in pairs(teamAutomoverData.nodeData) do
			if otherNodeData.zoneBox:IntersectsBox(overlapCheckBox) then
				node.ToDelete = true;
				return false;
			end
		end

		teamAutomoverData.nodeData[nodeID] = {
			pos = Vector(node.Pos.X, node.Pos.Y),
			presetName = node.PresetName,
			size = Vector(width, height),
			zoneBox = Box(Vector(node.Pos.X - width * 0.5, node.Pos.Y - height * 0.5), Vector(node.Pos.X + width * 0.5, node.Pos.Y + height * 0.5)),
			zoneInternalBox = Box(Vector(node.Pos.X - width * 0.25, node.Pos.Y - height * 0.25), Vector(node.Pos.X + width * 0.25, node.Pos.Y + height * 0.25)),
			connectedNodeData = {},
			connectingAreas = {},
		};
		teamAutomoverData.nodeDataCount = teamAutomoverData.nodeDataCount + 1;

		if node.PresetName == "Teleporter Node" then
			teamAutomoverData.teleporterNodes[nodeID] = true;
			teamAutomoverData.teleporterNodesCount = teamAutomoverData.teleporterNodesCount + 1;
		end

		for _, affectedNodeID in pairs(Automovers_CheckConnections(node.Team, nodeID)) do
			Automovers_CheckConnections(node.Team, affectedNodeID);
		end

		teamAutomoverData.nodeChangeCount = teamAutomoverData.nodeChangeCount + 1;
	end
	return true;
end

function Automovers_RemoveNode(node)
	local teamAutomoverData = AutomoverData[node.Team];
	local nodeID = node.UniqueID;

	if teamAutomoverData.nodeData[nodeID] ~= nil then
		removeNodeData(teamAutomoverData, nodeID);

		-- Nodes that were connected to this one get added again, to have their connections worked out without it.
		for otherNodeID, otherNodeData in pairs(teamAutomoverData.nodeData) do
			for _, connectedNodeData in pairs(otherNodeData.connectedNodeData) do
				if connectedNodeData.nodeID == nodeID then
					removeNodeData(teamAutomoverData, otherNodeID);
					local otherNode = MovableMan:FindObjectByUniqueID(otherNodeID);
					if otherNode then
						otherNode:SetNumberValue("shouldReaddNode", 1);
					end
					break;
				end
			end
		end

		teamAutomoverData.nodeChangeCount = teamAutomoverData.nodeChangeCount + 1;
	end
end

local function pathBetweenNodesIsNotObstructed(startNodeData, targetNodeData, direction)
	local smallerNodeZoneSize = Vector(math.min(startNodeData.size.X, targetNodeData.size.X), math.min(startNodeData.size.Y, targetNodeData.size.Y));

	local spreadRaysHorizontally = direction == Directions.Up or direction == Directions.Down;
	local rayOffsets = {
		spreadRaysHorizontally and Vector(-smallerNodeZoneSize.X * 0.25, 0) or Vector(0, -smallerNodeZoneSize.Y * 0.25),
		Vector(),
		spreadRaysHorizontally and Vector(smallerNodeZoneSize.X * 0.25, 0) or Vector(0, smallerNodeZoneSize.Y * 0.25),
	};

	local checkWrapping = SceneMan.SceneWrapsX or SceneMan.SceneWrapsY;
	local rayVector1 = SceneMan:ShortestDistance(startNodeData.pos, targetNodeData.pos, checkWrapping);
	local rayVector2 = SceneMan:ShortestDistance(targetNodeData.pos, startNodeData.pos, checkWrapping);
	for _, rayOffset in ipairs(rayOffsets) do
		if SceneMan:CastStrengthRay(startNodeData.pos + rayOffset, rayVector1, 15, Vector(), 4, 0, true) or SceneMan:CastStrengthRay(targetNodeData.pos + rayOffset, rayVector2, 15, Vector(), 4, 0, true) then
			return false;
		end
	end
	return true;
end

function Automovers_CheckConnections(team, nodeID)
	local teamAutomoverData = AutomoverData[team];

	local nodeData = teamAutomoverData.nodeData[nodeID];
	local nodesInDirections = { [Directions.Up] = {}, [Directions.Down] = {}, [Directions.Left] = {}, [Directions.Right] = {} };
	local affectedNodeIDs = {};

	local thisNodeIsHorizontalOnly = nodeData.presetName:find("Horizontal Only");
	local thisNodeIsVerticalOnly = nodeData.presetName:find("Vertical Only");

	local checkWrapping = SceneMan.SceneWrapsX or SceneMan.SceneWrapsY;

	for otherNodeID, otherNodeData in pairs(teamAutomoverData.nodeData) do
		if MovableMan:IsParticle(MovableMan:FindObjectByUniqueID(otherNodeID)) and (not teamAutomoverData.teleporterNodes[nodeID] or not teamAutomoverData.teleporterNodes[otherNodeID]) then
			local otherNodeIsHorizontalOnly = otherNodeData.presetName:find("Horizontal Only");
			local otherNodeIsVerticalOnly = otherNodeData.presetName:find("Vertical Only");
			local distanceToOtherNode = SceneMan:ShortestDistance(nodeData.pos, otherNodeData.pos, checkWrapping);
			local width = nodeData.size.X * 0.5 + nodeData.size.X * 0.5;
			local height = nodeData.size.Y * 0.5 + nodeData.size.Y * 0.5;
			if not thisNodeIsHorizontalOnly and not otherNodeIsHorizontalOnly and distanceToOtherNode.Y <= -height and distanceToOtherNode.X == 0 then
				table.insert(nodesInDirections[Directions.Up], otherNodeID);
			elseif not thisNodeIsHorizontalOnly and not otherNodeIsHorizontalOnly and distanceToOtherNode.Y >= height and distanceToOtherNode.X == 0 then
				table.insert(nodesInDirections[Directions.Down], otherNodeID);
			elseif not thisNodeIsVerticalOnly and not otherNodeIsVerticalOnly and distanceToOtherNode.X <= -width and distanceToOtherNode.Y == 0 then
				table.insert(nodesInDirections[Directions.Left], otherNodeID);
			elseif not thisNodeIsVerticalOnly and not otherNodeIsVerticalOnly and distanceToOtherNode.X >= width and distanceToOtherNode.Y == 0 then
				table.insert(nodesInDirections[Directions.Right], otherNodeID);
			end
		end
	end

	for direction, nodesInDirection in pairs(nodesInDirections) do
		local closestNodeID;
		local distanceToClosestNode;
		for _, nodeInDirectionID in pairs(nodesInDirection) do
			local distanceToNode = SceneMan:ShortestDistance(nodeData.pos, teamAutomoverData.nodeData[nodeInDirectionID].pos, checkWrapping);
			if (distanceToClosestNode == nil or distanceToNode.SqrMagnitude < distanceToClosestNode.SqrMagnitude) then
				closestNodeID = nodeInDirectionID;
				distanceToClosestNode = distanceToNode;
			end
		end
		
		if closestNodeID ~= nil and pathBetweenNodesIsNotObstructed(nodeData, teamAutomoverData.nodeData[closestNodeID], direction) then
			affectedNodeIDs[direction] = closestNodeID;
			nodeData.connectedNodeData[direction] = { nodeID = closestNodeID, distance = distanceToClosestNode };
			if nodeData.connectingAreas[direction] == nil then
				nodeData.connectingAreas[direction] = Area();
			end
		end
	end
	return affectedNodeIDs;
end
