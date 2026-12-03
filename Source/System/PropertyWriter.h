#pragma once

#include "Hash.h"

#include <concepts>
#include <functional>
#include <memory>
#include <string>
#include <string_view>
#include <type_traits>
#include <vector>

namespace RTE {

	class Serializable;
	class Entity;

	/// A property's name, which is hashed along with its value. Written as a string literal, its hash is worked out at compile time.
	/// A name that's only known at runtime, such as a custom value's key, has to be passed as PropName(text) explicitly.
	struct PropName {
		/// Constructor method used to instantiate a PropName from a string literal, hashing it at compile time.
		/// @param text The name.
		template <size_t Length> consteval PropName(const char (&text)[Length]) :
		    m_Text(text, Length - 1), m_Hash(Hash(std::string_view(text, Length - 1))) {}

		/// Constructor method used to instantiate a PropName from a name that's only known at runtime.
		/// @param text The name. It has to outlive this PropName.
		explicit PropName(std::string_view text) :
		    m_Text(text), m_Hash(Hash(text)) {}

		std::string_view m_Text; //!< The name.
		uint64_t m_Hash; //!< The hash of the name.
	};

	/// Gets the hash of a value as HashWriter writes it, to compare a part against the reference's.
	/// @param value The value. A pointer to a Serializable is followed to what it points at.
	/// @return The value's hash.
	template <typename Type> uint64_t HashOf(const Type& value);

	/// Which object a getter given to a PropertyWriter belongs to: the class of a pointer to a member, or the parameter of a lambda.
	template <typename Getter> struct GetterOwner : GetterOwner<decltype(&std::remove_cvref_t<Getter>::operator())> {};
	template <typename Field, typename Class> struct GetterOwner<Field Class::*> { using Type = Class; };
	template <typename Result, typename Lambda, typename Argument> struct GetterOwner<Result (Lambda::*)(Argument) const> { using Type = std::remove_cvref_t<Argument>; };
	template <typename Getter> using GetterOwnerType = typename GetterOwner<std::remove_cvref_t<Getter>>::Type;

	/// Whether something given to a PropertyWriter is a getter, a pointer to a member or a method, or a lambda taking the object, rather than a value to write.
	template <typename Type> concept PropertyGetter = std::is_member_pointer_v<std::remove_cvref_t<Type>> || requires { &std::remove_cvref_t<Type>::operator(); };

	/// Includes every item of a list, for lists that don't leave any out.
	struct AlwaysIncluded {
		template <typename Owner, typename Item> bool operator()(const Owner&, const Item&) const { return true; }
	};

	/// What every writer has in common: a Serializable's WriteTo is written once against this, and each writer decides what writing a property means.
	///
	/// A WriteTo gives each property as a getter, a pointer to a member or a method such as &MOSprite::m_Mass, or a lambda taking the object when the value is worked out.
	/// The writer applies the getter to the object being written, so WriteTo never reads the object's members itself.
	///
	/// What's here is what each of those means when everything is written: HashWriter takes it as it is. A writer that writes less, as IniWriter does, declares its own
	/// version of what it changes, which hides the one here, and decides what to leave out by whatever it knows that WriteTo doesn't. WriteTo doesn't know what that is.
	///
	/// Each writer derives from this with itself as Derived, and must provide these, which this calls on it:
	/// NewProperty(PropName), operator<< for each kind of value, ObjectStart(className), ObjectEnd(), NoObject(),
	/// WriteIdentity() for an Entity's CopyOf and name, and WriteUnordered(items, writeItem) for a collection whose order means nothing.
	template <typename Derived> class PropertyWriter {

	public:
#pragma region Writing Operations
		/// Creates a new line and writes the name of the specified property, followed by its value.
		/// @param propName The name of the property to be written.
		/// @param propValue The value of the property.
		template <typename Type>
		requires(!PropertyGetter<Type>)
		void NewProperty(PropName propName, const Type& propValue) {
			Self().NewProperty(propName);
			Self() << propValue;
		}

		/// Gets whether a property of the object being written is to be written, for what can't be written by the methods below, such as a property that's only written along with another.
		/// @param getter A pointer to the member, or a lambda taking the object.
		/// @return Whether the property is to be written.
		template <PropertyGetter Getter> bool ShouldWrite([[maybe_unused]] Getter&& getter) const { return true; }

		/// Writes a property, whose value is what the getter gives for the object being written.
		/// @param propName The name of the property to be written.
		/// @param getter A pointer to the member, or a lambda taking the object.
		template <PropertyGetter Getter> void NewProperty(PropName propName, Getter&& getter) {
			using Owner = GetterOwnerType<Getter>;
			NewProperty(propName, std::invoke(getter, Current<Owner>()));
		}

		/// Writes a reference to a preset.
		/// @param propName The name of the property to be written.
		/// @param getter A pointer to the member, or a lambda taking the object, giving a pointer to the preset or nullptr.
		template <typename Getter> void NewPresetReferenceProperty(PropName propName, Getter&& getter) {
			using Owner = GetterOwnerType<Getter>;
			NewPropertyWithPresetReference(propName, std::invoke(getter, Current<Owner>()));
		}

		/// Creates a new line and writes the name of the specified property, followed by a reference to a preset, in the form PresetMan::GetEntityPreset reads.
		/// @param propName The name of the property to be written.
		/// @param preset The preset referred to, or nullptr for none.
		template <typename Type> void NewPropertyWithPresetReference(PropName propName, const Type* preset) {
			Self().NewProperty(propName);

			if (preset == nullptr) {
				Self().NoObject();
			} else {
				Self().ObjectStart(preset->GetClassName());
				NewProperty("CopyOf", preset->GetModuleAndPresetName());
				Self().ObjectEnd();
			}
		}

		/// Writes a part that may be missing, if it's there.
		/// @param propName The name of the property to be written.
		/// @param getter A pointer to the member, or a lambda taking the object, giving a pointer to the part or nullptr.
		template <typename Getter> void NewOptionalEntityPointerProperty(PropName propName, Getter&& getter) {
			using Owner = GetterOwnerType<Getter>;
			if (const auto& part = std::invoke(getter, Current<Owner>()); part != nullptr) {
				NewProperty(propName, *part);
			}
		}

		/// Writes a part that's always there.
		/// @param propName The name of the property to be written.
		/// @param getter A pointer to the member, or a lambda taking the object, giving a pointer to the part. It can't be null.
		template <typename Getter> void NewEntityPointerProperty(PropName propName, Getter&& getter) {
			using Owner = GetterOwnerType<Getter>;
			NewProperty(propName, *std::invoke(getter, Current<Owner>()));
		}

		/// Writes a list of items where order matters, each as an insertion.
		/// @param clearPhrase The phrase used to wipe the contents of the list, for a writer that writes only what comes after the reference's list.
		/// @param insertionPhrase The phrase used to push an item to the back of the list.
		/// @param getter A pointer to the member, or a lambda taking the object, giving the list.
		template <typename Getter> void NewSequence(PropName clearPhrase, PropName insertionPhrase, Getter&& getter) {
			Self().WriteSequence(clearPhrase, getter, [](const auto& item) { return HashOf(item); }, [&](const auto& item) { NewProperty(insertionPhrase, item); }, AlwaysIncluded());
		}

		/// Writes a list of pointers where order matters, each as an insertion.
		/// @param clearPhrase The phrase used to wipe the contents of the list, for a writer that writes only what comes after the reference's list.
		/// @param insertionPhrase The phrase used to push an item to the back of the list.
		/// @param getter A pointer to the member, or a lambda taking the object, giving the list.
		/// @param isIncluded Whether an item is one to consider at all, given the object the list belongs to and the item.
		template <typename Getter, typename IsIncluded = AlwaysIncluded> void NewPointerSequence(PropName clearPhrase, PropName insertionPhrase, Getter&& getter, IsIncluded&& isIncluded = {}) {
			Self().WriteSequence(clearPhrase, getter, [](const auto& item) { return HashOf(*item); }, [&](const auto& item) { NewProperty(insertionPhrase, *item); }, isIncluded);
		}

		/// Writes a list of preset references where order matters, comparing only which preset each is.
		/// Each is written as its class with the preset's module and name nested under it as PresetName, the form Loadout reads.
		/// @param clearPhrase The phrase used to wipe the contents of the list, for a writer that writes only what comes after the reference's list.
		/// @param insertionPhrase The phrase used to push an item to the back of the list.
		/// @param getter A pointer to the member, or a lambda taking the object, giving the list.
		template <typename Getter> void NewPresetNameSequence(PropName clearPhrase, PropName insertionPhrase, Getter&& getter) {
			Self().WriteSequence(clearPhrase, getter, [](const auto& item) { return Hash(item->GetEntityCharacteristic()); },
			    [&](const auto& item) {
				    Self().NewProperty(insertionPhrase);
				    Self().ObjectStart(item->GetClassName());
				    NewProperty("PresetName", item->GetModuleAndPresetName());
				    Self().ObjectEnd();
			    },
			    AlwaysIncluded());
		}

		/// Writes a list of unaltered copies of presets where order matters, comparing only which preset each is.
		/// Each is written as a copy of its preset, for properties which read an object instead of a preset reference.
		/// @param clearPhrase The phrase used to wipe the contents of the list, for a writer that writes only what comes after the reference's list.
		/// @param insertionPhrase The phrase used to push an item to the back of the list.
		/// @param getter A pointer to the member, or a lambda taking the object, giving the list.
		template <typename Getter> void NewPresetCopySequence(PropName clearPhrase, PropName insertionPhrase, Getter&& getter) {
			Self().WriteSequence(clearPhrase, getter, [](const auto& item) { return Hash(item->GetEntityCharacteristic()); },
			    [&](const auto& item) {
				    Self().NewProperty(insertionPhrase);
				    Self().ObjectStart(item->GetClassName());
				    NewProperty("CopyOf", item->GetModuleAndPresetName());
				    Self().ObjectEnd();
			    },
			    AlwaysIncluded());
		}

		/// Writes every item of a collection.
		/// @param clearPhrase The phrase used to wipe the contents of the collection, for a writer that writes only when it differs from the reference's.
		/// @param insertionPhrase The phrase used to add an item to the collection.
		/// @param getter A pointer to the member, or a lambda taking the object, giving the collection.
		template <typename Getter> void NewCollection(PropName clearPhrase, PropName insertionPhrase, Getter&& getter) {
			Self().WriteCollection(clearPhrase, getter, [&](const auto& item) { NewProperty(insertionPhrase, item); }, false);
		}

		/// Writes every item of a collection whose order means nothing. Its items hash the same however they happen to be laid out.
		/// @param clearPhrase The phrase used to wipe the contents of the collection, for a writer that writes only when it differs from the reference's.
		/// @param getter A pointer to the member, or a lambda taking the object, giving the collection.
		/// @param writeItem Writes one item.
		template <typename Getter, typename WriteItem> void NewUnorderedCollection(PropName clearPhrase, Getter&& getter, WriteItem&& writeItem) {
			Self().WriteCollection(clearPhrase, getter, writeItem, true);
		}
#pragma endregion

#pragma region Objects
		/// Gets the object being written, as the class whose WriteTo is asking.
		/// @return The object being written.
		template <typename Class> const Class& Current() const { return static_cast<const Class&>(*m_Current.back()); }

		/// Writes an object, through its WriteTo.
		/// It's a template only so that Serializable, which this header can't include, is complete by the time the call to Write is checked.
		/// @param object The object to write.
		template <typename Object> void WriteObject(const Object& object) {
			m_Current.push_back(&object);
			object.Write(Self());
			m_Current.pop_back();
		}
#pragma endregion

	protected:
		/// Writes the items of a list where order matters, whichever are included, as a writer that writes everything does. IniWriter has its own.
		/// @param getter A pointer to the member, or a lambda taking the object, giving the list.
		/// @param writeItem Writes an item.
		/// @param isIncluded Whether an item is one to write at all, given the object the list belongs to and the item.
		template <typename Getter, typename GetHash, typename WriteItem, typename IsIncluded>
		void WriteSequence(PropName, Getter&& getter, GetHash&&, WriteItem&& writeItem, IsIncluded&& isIncluded) {
			using Owner = GetterOwnerType<Getter>;
			const Owner& current = Current<Owner>();
			for (const auto& item: std::invoke(getter, current)) {
				if (isIncluded(current, item)) {
					writeItem(item);
				}
			}
		}

		/// Writes every item of a collection, as a writer that writes everything does. IniWriter has its own.
		/// @param getter A pointer to the member, or a lambda taking the object, giving the collection.
		/// @param writeItem Writes one item.
		/// @param isUnordered Whether the collection's order means nothing.
		template <typename Getter, typename WriteItem> void WriteCollection(PropName, Getter&& getter, WriteItem&& writeItem, bool isUnordered) {
			using Owner = GetterOwnerType<Getter>;
			const auto& items = std::invoke(getter, Current<Owner>());
			if (isUnordered) {
				Self().WriteUnordered(items, writeItem);
			} else {
				for (const auto& item: items) {
					writeItem(item);
				}
			}
		}

		std::vector<const Serializable*> m_Current; //!< The object being written at each level, the innermost last.

	private:
		/// Gets this as the writer it really is.
		/// @return This writer.
		Derived& Self() { return static_cast<Derived&>(*this); }
	};
} // namespace RTE
