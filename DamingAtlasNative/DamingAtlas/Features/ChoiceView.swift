import SwiftUI

struct ChoiceView: View {
    @State private var step = 0
    @State private var selectedOption: Int?
    @State private var finished = false

    private var question: ChoiceQuestion { ChoiceQuestion.all[step] }

    var body: some View {
        ScrollView {
            if finished {
                ChoiceEnding(restart: restart)
            } else {
                VStack(alignment: .leading, spacing: 18) {
                    HStack {
                        Text("甲申 · 第\(step + 1)问")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(DamingTheme.accent)
                        Spacer()
                        Text("\(step + 1) / \(ChoiceQuestion.all.count)")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(DamingTheme.faint)
                    }
                    ProgressView(value: Double(step + 1), total: Double(ChoiceQuestion.all.count))
                        .tint(DamingTheme.accent)
                    Text(question.prompt)
                        .font(.system(size: 24, weight: .semibold, design: .serif))
                        .foregroundStyle(DamingTheme.primaryText)

                    ForEach(Array(question.options.enumerated()), id: \.offset) { entry in
                        Button {
                            selectedOption = entry.offset
                        } label: {
                            Text(entry.element.text)
                                .font(.system(.body, design: .serif))
                                .foregroundStyle(DamingTheme.primaryText)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(14)
                                .background(
                                    selectedOption == entry.offset
                                        ? DamingTheme.accentDeep
                                        : DamingTheme.surface
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .stroke(
                                            selectedOption == entry.offset ? DamingTheme.accent : Color.clear,
                                            lineWidth: 1
                                        )
                                )
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }

                    if let selectedOption {
                        DamingCard {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("史实推演")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(DamingTheme.accent)
                                Text(question.options[selectedOption].consequence)
                                    .font(.system(.body, design: .serif))
                                    .foregroundStyle(DamingTheme.secondary)
                                    .lineSpacing(5)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        Button {
                            advance()
                        } label: {
                            Text(step == ChoiceQuestion.all.count - 1 ? "看史实结局" : "继续")
                                .font(.headline)
                                .foregroundStyle(DamingTheme.ink)
                                .frame(maxWidth: .infinity, minHeight: 52)
                                .background(DamingTheme.paper)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(20)
            }
        }
        .background(DamingTheme.ground)
        .navigationTitle("甲申")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func advance() {
        guard let selectedOption else { return }
        if step == ChoiceQuestion.all.count - 1 {
            finished = true
        } else {
            step += 1
            self.selectedOption = nil
        }
    }

    private func restart() {
        step = 0
        selectedOption = nil
        finished = false
    }
}

private struct ChoiceEnding: View {
    let restart: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("甲申三月十九日")
                .font(.caption.weight(.semibold))
                .foregroundStyle(DamingTheme.accent)
            Text("王朝之亡，亡于每一次应对的代价。")
                .font(.system(size: 29, weight: .bold, design: .serif))
                .foregroundStyle(DamingTheme.primaryText)
            Text("南迁争到城破没有结论，调兵受制于空库与关外，议和无人肯署名，守城兵数月无饷。三线不是被外敌一齐打断，而是在每一次推迟、推责与加派之后同时失效。")
                .font(.system(.body, design: .serif))
                .lineSpacing(7)
                .foregroundStyle(DamingTheme.secondary)
            DamingCard {
                VStack(alignment: .leading, spacing: 8) {
                    Text("史实结局")
                        .font(.headline)
                    Text("三月十九日，崇祯自缢煤山。此前十七年，他易阁臣五十人，诛总督七人、巡抚十一人。问责越密，愿意担责的人越少；最后一次需要有人为南迁署名时，满朝无人肯落款。")
                        .font(.system(.subheadline, design: .serif))
                        .foregroundStyle(DamingTheme.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            Button("重新选择", action: restart)
                .buttonStyle(.borderedProminent)
                .tint(DamingTheme.accent)
        }
        .padding(20)
    }
}

private struct ChoiceQuestion {
    let prompt: String
    let options: [ChoiceOption]

    static let all: [ChoiceQuestion] = [
        ChoiceQuestion(
            prompt: "正月，李自成在西安建国，山西告急。有人密请南迁，先保半壁。你如何决断？",
            options: [
                ChoiceOption("即刻南迁，命太子先行南京", "崇祯确有此念，但需要大臣先开口担责。一旦南迁，留守者必被问责，主张者日后也可能被清算。"),
                ChoiceOption("留守北京，号召天下勤王", "勤王诏发了，可调得动的兵在辽东，调兵要钱，国库已空；调吴三桂入关又等于放弃关外。"),
                ChoiceOption("交廷议公决，让群臣拿主意", "南迁之议从正月争到三月，谁都怕担弃京师之名，遂无决议。")
            ]
        ),
        ChoiceQuestion(
            prompt: "二月，有人建议调辽东吴三桂率关宁铁骑入卫京师。你核准吗？",
            options: [
                ChoiceOption("准。弃宁远，全军入卫", "吴三桂部行动迟缓，未至而京已破。弃守宁远又等于把关外让给清军。"),
                ChoiceOption("不准。辽东不可空", "保住关外，却保不住京师。两线同时告急时，任何选择都必须放弃一头。"),
                ChoiceOption("先要户部算清粮饷再定", "户部拿不出银子。财政断在万历、天启以来的加派与矿税里。")
            ]
        ),
        ChoiceQuestion(
            prompt: "三月十七日，李自成遣使入城议和，请割西北、犒银百万。你答应吗？",
            options: [
                ChoiceOption("允其议，先缓兵", "无人肯在和议上署名。与流寇议和的罪名，比城破更让文官恐惧。"),
                ChoiceOption("拒绝，死守以待勤王", "守城兵已数月未领饷，次日太监开彰义门。财政断掉之后，忠诚也有价格。"),
                ChoiceOption("拖到明日再议", "史实里就是拖。三月十八日夜，城破。时间不在犹豫者一边。")
            ]
        ),
        ChoiceQuestion(
            prompt: "城破在即。你面前还有最后一件事：如何处置你认为误国的大臣？",
            options: [
                ChoiceOption("诛之以正国法", "十七年里杀总督七人、巡抚十一人，换阁臣五十人；每一次问责都让下一个人更不敢担责。"),
                ChoiceOption("一个都不杀，命各自守城", "权力已被切割成无数个不肯签字的位置，皇帝的宽仁此刻无人承接。"),
                ChoiceOption("写下罪己诏，然后登煤山", "崇祯写了罪己诏。到最后，他仍在问是谁的错；账单却从来不是某一个人的错。")
            ]
        )
    ]
}

private struct ChoiceOption {
    let text: String
    let consequence: String

    init(_ text: String, _ consequence: String) {
        self.text = text
        self.consequence = consequence
    }
}
