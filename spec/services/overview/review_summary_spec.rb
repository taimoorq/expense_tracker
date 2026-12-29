require "rails_helper"

RSpec.describe Overview::ReviewSummary do
  it "counts review items and linked entry state from month entries" do
    # A fixed mid-month day keeps the entry that is due three days later inside the budget month.
    today = Date.new(2026, 6, 15)
    user = create(:user)
    account = create(:account, user:, name: "Checking")
    month = create(:budget_month, user:, month_on: today.beginning_of_month, label: today.strftime("%B %Y"))

    create(:expense_entry,
      budget_month: month,
      user: user,
      occurred_on: today,
      section: :fixed,
      category: "Utilities",
      payee: "Power Company",
      planned_amount: 95,
      account: nil,
      status: :planned)
    create(:expense_entry,
      budget_month: month,
      user: user,
      occurred_on: today + 3.days,
      section: :fixed,
      category: "Internet",
      payee: "Fiber Company",
      planned_amount: 70,
      account: nil,
      status: :planned)
    create(:expense_entry,
      budget_month: month,
      user: user,
      occurred_on: nil,
      section: :manual,
      category: nil,
      payee: nil,
      planned_amount: 20,
      account: nil,
      status: :planned)
    create(:expense_entry,
      budget_month: month,
      user: user,
      occurred_on: today,
      section: :income,
      category: "Paycheck",
      payee: "Employer",
      planned_amount: 2_000,
      actual_amount: nil,
      status: :paid,
      source_account: account)
    create(:expense_entry,
      budget_month: month,
      user: user,
      occurred_on: today,
      section: :fixed,
      category: "Subscription",
      payee: "Streaming",
      planned_amount: 15,
      actual_amount: 15,
      account: nil,
      status: :paid,
      auto_completed_at: 1.hour.ago)

    summary = described_class.new(entries: month.expense_entries.to_a, today:).call

    expect(summary[:due_planned_count]).to eq(1)
    expect(summary[:due_soon_count]).to eq(1)
    expect(summary[:missing_details_count]).to eq(1)
    expect(summary[:paid_missing_actual_count]).to eq(1)
    expect(summary[:auto_completed_count]).to eq(1)
    expect(summary[:review_attention_count]).to eq(4)
    expect(summary[:manual_entries_count]).to eq(5)
    expect(summary[:linked_entries_count]).to eq(1)
    expect(summary[:linked_paid_entries_count]).to eq(1)
  end
end
