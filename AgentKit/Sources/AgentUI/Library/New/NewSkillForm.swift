import AgentFiles
import SwiftUI

/// The form for a new skill (`Skills/<name>/SKILL.md`): its name, when to read it, the tools its
/// steps use (none is fine; only an agent that has them all can read it), and the steps.
struct NewSkillForm: View {
    let directory: AgentDirectory
    let onCreated: (LibraryItem) -> Void
    @State private var name = ""
    @State private var description = ""
    @State private var tools: Set<String> = []
    @State private var steps = ""

    /// DefinitionLimits' numbers (not public); the check says them in words when one is passed.

    var body: some View {
        DefinitionForm(kind: .skill, onCreate: create, onCreated: onCreated) {
            VStack(alignment: .leading, spacing: 10) {
                InfoRow(label: "名前") {
                    VStack(alignment: .leading, spacing: 3) {
                        TextField("weather", text: $name).textFieldStyle(.roundedBorder).font(.callout.monospaced())
                        Text("英小文字・数字・- で 32 字まで。/名前 で使う").font(.caption).foregroundStyle(.secondary)
                    }
                }
                InfoRow(label: "説明") {
                    VStack(alignment: .leading, spacing: 3) {
                        TextField("天気・気温・降水確率を調べるとき", text: $description).textFieldStyle(.roundedBorder).font(.callout)
                        HStack {
                            Text("いつ読むか。親の一覧の 1 行").font(.caption).foregroundStyle(.secondary)
                            Spacer(minLength: 0)
                            CharacterCount(text: description, limit: DefinitionLimits.descriptionCharacters)
                        }
                    }
                }
                InfoRow(label: "使うツール") {
                    VStack(alignment: .leading, spacing: 3) {
                        NameChecklist(items: directory.availableTools.map { NameChecklist.Item(name: $0) }, selection: $tools)
                        Text("手順が使うもの。これを全部持つエージェントだけが読める").font(.caption).foregroundStyle(.secondary)
                    }
                }
                InfoRow(label: "手順") {
                    VStack(alignment: .leading, spacing: 3) {
                        TextEditor(text: $steps)
                            .font(.callout)
                            .frame(height: 180)
                            .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Theme.hairline))
                        HStack {
                            Text("読むたびに会話に入る").font(.caption).foregroundStyle(.secondary)
                            Spacer(minLength: 0)
                            CharacterCount(text: steps, limit: DefinitionLimits.stepsCharacters)
                        }
                    }
                }
            }
        }
    }

    private func create() async throws -> LibraryItem {
        let name = name.trimmingCharacters(in: .whitespaces)
        let definition = SkillDefinition(
            name: name, description: description.trimmingCharacters(in: .whitespaces),
            tools: directory.availableTools.filter(tools.contains), steps: steps.trimmingCharacters(in: .whitespacesAndNewlines),
            file: DefinitionKind.skill.file(named: name, in: directory.folder))
        try await directory.create(definition)
        return LibraryItem(kind: .skill, name: definition.name)
    }
}
