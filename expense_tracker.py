"""
Project 09: Personal Expense Tracker and Budget Dashboard
Run: python expense_tracker.py
Input: expenses_raw.csv (same folder)
Output: expenses_cleaned.csv, monthly_summary.csv, category_summary.csv, data_quality_report.txt
"""
from pathlib import Path
import pandas as pd

BASE = Path(__file__).resolve().parent
INPUT = BASE / "expenses_raw.csv"
MONTHLY_BUDGET = 15000.00

CATEGORY_RULES = {
    "food": "Food", "grocery": "Food", "restaurant": "Food", "cafe": "Food",
    "metro": "Transport", "auto": "Transport", "cab": "Transport", "bus": "Transport",
    "book": "Education", "course": "Education", "stationery": "Education",
    "recharge": "Bills", "internet": "Bills", "electricity": "Bills",
    "clothing": "Shopping", "electronics": "Shopping",
    "medicine": "Health", "gym": "Health", "doctor": "Health",
    "movie": "Entertainment", "subscription": "Entertainment", "game": "Entertainment",
}

def categorise(row):
    existing = str(row.get("category", "")).strip()
    if existing and existing.lower() not in {"nan", "none"}:
        return existing
    description = str(row.get("description", "")).lower()
    for keyword, category in CATEGORY_RULES.items():
        if keyword in description:
            return category
    return "Uncategorised"

def main():
    if not INPUT.exists():
        raise FileNotFoundError(f"Place {INPUT.name} in the project folder.")
    df = pd.read_csv(INPUT)
    required = {"transaction_id", "date", "description", "category", "type", "amount", "payment_method"}
    missing_columns = required - set(df.columns)
    if missing_columns:
        raise ValueError(f"Missing columns: {sorted(missing_columns)}")

    initial_rows = len(df)
    duplicate_ids = int(df["transaction_id"].duplicated().sum())
    df = df.drop_duplicates(subset=["transaction_id"]).copy()
    df["date"] = pd.to_datetime(df["date"], errors="coerce")
    invalid_dates = int(df["date"].isna().sum())
    df = df.dropna(subset=["date"]).copy()
    df["amount"] = pd.to_numeric(df["amount"], errors="coerce")
    invalid_amounts = int(df["amount"].isna().sum())
    df = df.dropna(subset=["amount"])
    negative_amounts = int((df["amount"] < 0).sum())
    df = df[df["amount"] >= 0].copy()
    df["type"] = df["type"].astype(str).str.strip().str.title()
    df = df[df["type"].isin(["Expense", "Refund"])].copy()
    df["category"] = df.apply(categorise, axis=1)
    df["month"] = df["date"].dt.to_period("M").astype(str)
    # Refunds reduce net spending; source amounts remain positive.
    df["signed_amount"] = df.apply(lambda r: -r["amount"] if r["type"] == "Refund" else r["amount"], axis=1)

    monthly = df.groupby("month", as_index=False).agg(
        expense_total=("amount", lambda s: s[df.loc[s.index, "type"].eq("Expense")].sum()),
        refund_total=("amount", lambda s: s[df.loc[s.index, "type"].eq("Refund")].sum()),
        net_spend=("signed_amount", "sum"),
        transactions=("transaction_id", "count")
    )
    monthly["budget"] = MONTHLY_BUDGET
    monthly["budget_status"] = monthly["net_spend"].apply(
        lambda x: "OVER BUDGET" if x > MONTHLY_BUDGET else "Within budget"
    )
    category = df.groupby("category", as_index=False).agg(net_spend=("signed_amount", "sum"))
    category = category.sort_values("net_spend", ascending=False)

    df.to_csv(BASE / "expenses_cleaned.csv", index=False, date_format="%Y-%m-%d")
    monthly.to_csv(BASE / "monthly_summary.csv", index=False)
    category.to_csv(BASE / "category_summary.csv", index=False)
    report = [
        "DATA QUALITY REPORT",
        f"Rows in source: {initial_rows}",
        f"Duplicate transaction IDs removed: {duplicate_ids}",
        f"Invalid dates removed: {invalid_dates}",
        f"Invalid amounts removed: {invalid_amounts}",
        f"Negative amounts removed: {negative_amounts}",
        f"Rows after cleaning: {len(df)}",
        f"Uncategorised transactions remaining: {(df['category'] == 'Uncategorised').sum()}",
        "Refund treatment: refunds are subtracted from expenses to calculate net spend.",
        "Month grouping: calendar month derived from transaction date."
    ]
    (BASE / "data_quality_report.txt").write_text("\n".join(report), encoding="utf-8")
    print("\n".join(report))
    print("\nMonthly summary saved. Budget =", MONTHLY_BUDGET)

if __name__ == "__main__":
    main()
