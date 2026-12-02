#include "Loadout.h"
#include "PresetMan.h"
#include "MovableObject.h"
#include "ACraft.h"

using namespace RTE;

ConcreteClassInfo(Loadout, Entity, 0);

void Loadout::Clear() {
	m_Complete = true;
	m_pDeliveryCraft = 0;
	m_CargoItems.clear();
	m_MissingDeliveryCraft.reset();
	m_MissingCargoItems.clear();
}

/*
int Loadout::Create()
{
    if (Entity::Create() < 0)
        return -1;

    return 0;
}
*/

int Loadout::Create(const Loadout& reference) {
	Entity::Create(reference);

	m_Complete = reference.m_Complete;
	// These are preset instances, not owned by the reference or this.
	m_pDeliveryCraft = reference.m_pDeliveryCraft;

	m_CargoItems.clear();
	for (std::list<const SceneObject*>::const_iterator itr = reference.m_CargoItems.begin(); itr != reference.m_CargoItems.end(); ++itr)
		m_CargoItems.push_back(*itr);

	m_MissingDeliveryCraft = reference.m_MissingDeliveryCraft;
	m_MissingCargoItems = reference.m_MissingCargoItems;

	return 0;
}

int Loadout::ReadProperty(const std::string_view& propName, Reader& reader) {
	StartPropertyList(return Entity::ReadProperty(propName, reader));

	// Need to load all this stuff without the assumption that it all is available. Mods might have changed etc so things might still not be around, and that's ok.
	MatchProperty("DeliveryCraft",
	              {
		              std::string className;
		              std::string presetName;
		              // Load class name and then preset instance name
		              reader >> className;
		              // Ignore the property name, just interested in the value
		              if (reader.ReadPropName() != "PresetName")
			              reader.ReportError("Expected property \"PresetName\" not found when reading BuyMenu Loadout settings!");
		              // Read the preset's name and try to find it
		              presetName = reader.ReadPropValue();
		              // It's OK if we can't find it.. just means we aren't a complete loadout
		              m_pDeliveryCraft = dynamic_cast<const ACraft*>(g_PresetMan.GetEntityPreset(className, presetName, -1));
		              if (!m_pDeliveryCraft) {
			              m_Complete = false;
			              m_MissingDeliveryCraft = (MissingPreset{className, presetName});
		              } else {
			              m_MissingDeliveryCraft.reset();
		              }
		              // Artificially end reading this property since we got all we needed
		              reader.NextProperty();
	              });
	MatchProperty("_ClearCargoItems", {
		reader.ReadPropValue();
		m_CargoItems.clear();
		m_MissingCargoItems.clear();
	});
	MatchProperty("AddCargoItem",
	              {
		              std::string className;
		              std::string presetName;
		              // Load class name and then preset instance name
		              reader >> className;
		              // Ignore the property name, just interested in the value
		              if (reader.ReadPropName() != "PresetName")
			              reader.ReportError("Expected property \"PresetName\" not found when reading BuyMenu Loadout settings!");
		              // Read the preset's name and try to find it
		              presetName = reader.ReadPropValue();
		              // It's OK if we can't find it.. just means we aren't a complete loadout
		              const MovableObject* pCargo = dynamic_cast<const MovableObject*>(g_PresetMan.GetEntityPreset(className, presetName, -1));
		              if (!pCargo) {
			              m_Complete = false;
			              m_MissingCargoItems.emplace_back((m_CargoItems.size()), (MissingPreset{className, presetName}));
		              } else {
			              m_CargoItems.push_back(pCargo);
		              }

		              // Artificially end reading this property since we got all we needed
		              reader.NextProperty();

		              pCargo = 0;
	              });

	EndPropertyList;
}

template <typename WriterType> int Loadout::WriteTo(WriterType& writer) const {
	Entity::WriteTo(writer);

	auto writePresetName = [&writer](PropName propName, const std::string& className, const std::string& presetName) {
		writer.NewProperty(propName);
		writer.ObjectStart(className);
		writer.NewProperty("PresetName", presetName);
		writer.ObjectEnd();
	};

	// The form a Loadout reads can't say there's no craft, so a craft the preset has and this doesn't can't be written.
	if (m_pDeliveryCraft != nullptr && writer.ShouldWrite(&Loadout::m_pDeliveryCraft)) {
		writePresetName("DeliveryCraft", m_pDeliveryCraft->GetClassName(), m_pDeliveryCraft->GetModuleAndPresetName());
	} else if (m_pDeliveryCraft == nullptr && m_MissingDeliveryCraft) {
		writePresetName("DeliveryCraft", m_MissingDeliveryCraft->ClassName, m_MissingDeliveryCraft->PresetName);
	}

	if (m_MissingCargoItems.empty()) {
		writer.NewPresetNameSequence("_ClearCargoItems", "AddCargoItem", &Loadout::m_CargoItems);
	} else {
		// What couldn't be found goes back where it was among what could, so all of the cargo is written.
		// TODO: This is the one part of writing a Loadout that can't be said with a sequence, and so has to ask what it's written against.
		if constexpr (std::same_as<WriterType, IniWriter>) {
			if (const Loadout* reference = writer.template Reference<Loadout>(); reference && (!reference->m_CargoItems.empty() || !reference->m_MissingCargoItems.empty())) {
				writer.NewProperty("_ClearCargoItems", 1);
			}
		}
		
		std::vector<std::pair<size_t, MissingPreset>>::const_iterator missingItem = m_MissingCargoItems.begin();
		size_t foundItemCount = 0;

		for (const SceneObject* cargoItem: m_CargoItems) {
			for (; missingItem != m_MissingCargoItems.end() && missingItem->first <= foundItemCount; ++missingItem) {
				writePresetName("AddCargoItem", missingItem->second.ClassName, missingItem->second.PresetName);
			}

			writePresetName("AddCargoItem", cargoItem->GetClassName(), cargoItem->GetModuleAndPresetName());
			++foundItemCount;
		}

		for (; missingItem != m_MissingCargoItems.end(); ++missingItem) {
			writePresetName("AddCargoItem", missingItem->second.ClassName, missingItem->second.PresetName);
		}
	}

	return 0;
}
template int Loadout::WriteTo(IniWriter& writer) const;
template int Loadout::WriteTo(HashWriter& writer) const;

/*
void Loadout::Destroy(bool notInherited)
{
//  delete;

    if (!notInherited)
        Entity::Destroy();
    Clear();
}
*/

Actor* Loadout::CreateFirstActor(int nativeModule, float foreignMult, float nativeMult, float& costTally) const {
	// The Actor instance we return and pass ownership of
	Actor* pReturnActor = 0;

	// Now go through the cargo list of items and load new instances of all
	// Devices into inventory of an instance of the first Actor found in the list
	if (!m_CargoItems.empty()) {
		// Go through the list of things ordered, and give any actors all the items that is present after them,
		// until the next actor. Also, the first actor gets all stuff in the list above him.
		MovableObject* pInventoryObject = 0;
		Actor* pActor = nullptr;
		std::list<MovableObject*> tempCargo;
		for (std::list<const SceneObject*>::const_iterator itr = m_CargoItems.begin(); itr != m_CargoItems.end(); ++itr) {
			// Add to the total cost tally
			costTally += (*itr)->GetGoldValue(nativeModule, foreignMult, nativeMult);
			// Make copy of the preset instance in the list
			pInventoryObject = dynamic_cast<MovableObject*>((*itr)->Clone());
			// See if it's actually a passenger, as opposed to a regular item
			pActor = dynamic_cast<Actor*>(pInventoryObject);
			// If it's an actor, then set its team and add it to the Craft's inventory!
			if (pActor) {
				// If this is the first passenger, then give him all the shit found in the list before him
				if (!pReturnActor) {
					for (std::list<MovableObject*>::iterator iItr = tempCargo.begin(); iItr != tempCargo.end(); ++iItr)
						pActor->AddInventoryItem(*iItr);
				}
				// This isn't the first passenger, so give the previous guy all the stuff that was found since processing him
				else {
					// Go through the temporary list and give the previous, real first actor all the stuff
					for (std::list<MovableObject*>::iterator iItr = tempCargo.begin(); iItr != tempCargo.end(); ++iItr)
						pReturnActor->AddInventoryItem(*iItr);
					// Clear out the temporary cargo list since we've assigned all the stuff in it to the return Actor
					tempCargo.clear();

					// REMOVE the value of this bookend actor from the total cost tally - he is not included!
					costTally -= pActor->GetGoldValue(nativeModule, foreignMult, nativeMult);
					// Also stop going through the list; we only need ONE Actor.. so destroy the instance we jsut created of a second one.
					delete pActor;
					pActor = nullptr;
					// STOP!
					break;
				}
				// Clear out the temporary cargo list since we've assigned all the stuff in it to the return Actor
				tempCargo.clear();

				// Now set the current Actor as the one we return; he'll eventually get everything found after him as well
				pReturnActor = pActor;
				// Set the position and team etc for the Actor we are prepping to spawn
				pReturnActor->SetControllerMode(Controller::CIM_AI);
				pReturnActor->SetAIMode(Actor::AIMODE_SENTRY);
			}
			// If not an Actor, then add it to the temp list of items which will be added to the last passenger's inventory
			else
				tempCargo.push_back(pInventoryObject);
		}
		pActor = 0;

		// If there was a last passenger and only things after him, stuff all the items into his inventory
		if (pReturnActor) {
			// Passing ownership
			for (std::list<MovableObject*>::iterator iItr = tempCargo.begin(); iItr != tempCargo.end(); ++iItr)
				pReturnActor->AddInventoryItem(*iItr);
			tempCargo.clear();
		}
		// If there wa NO actor in the Loadout's cargo list, then see if there's a craft we can stuff thigns into instead
		else if (m_pDeliveryCraft) {
			// The craft is now the Actor we are spawning, so make an instance
			pReturnActor = dynamic_cast<Actor*>(m_pDeliveryCraft->Clone());
			// Add the cost of the ship
			costTally += pReturnActor->GetGoldValue(nativeModule, foreignMult, nativeMult);
			// Fill it with the stuff, passing ownership
			for (std::list<MovableObject*>::iterator iItr = tempCargo.begin(); iItr != tempCargo.end(); ++iItr)
				pReturnActor->AddInventoryItem(*iItr);
			tempCargo.clear();
		}
	}

	// PASSING OWNERSHIP
	return pReturnActor;
}

SceneObject* Loadout::CreateFirstDevice(int nativeModule, float foreignMult, float nativeMult, float& costTally) const {
	// The Actor instance we return and pass ownership of
	SceneObject* pReturnObject = 0;

	// Now go through the Loadout list of items and load new instances of all
	// Devices into inventory of an instance of the first Actor found in the list
	if (!m_CargoItems.empty()) {
		for (std::list<const SceneObject*>::const_iterator itr = m_CargoItems.begin(); itr != m_CargoItems.end(); ++itr) {
			// If not an Actor, then we should create and return it.
			if (!dynamic_cast<const Actor*>(*itr)) {
				pReturnObject = dynamic_cast<SceneObject*>((*itr)->Clone());
				// Add to the total cost tally
				costTally += pReturnObject->GetGoldValue(nativeModule, foreignMult, nativeMult);
				// We're done
				break;
			}
		}
	}

	// PASSING OWNERSHIP
	return pReturnObject;
}
