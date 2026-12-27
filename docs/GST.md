# GST invoices: for your accountant to check

GST is off in the app until the parlour turns it on in **Settings → GST Invoices**. Please check these rules and a sample invoice before that happens. Nothing here is tax advice.

## What the app does

| Topic | Rule in the app |
|---|---|
| Prices | They include GST. The customer pays the same as before, and the invoice shows the tax inside the total |
| Rate on services | 5% to begin with, and it can be changed. Public guides give 5% without input tax credit for salon services since 22 September 2025, but some still show the old 18% |
| Rate on products | 18% to begin with. Each product can have a rate of its own |
| CGST and SGST | Half of the rate each. IGST isn't supported, as the service is given at the parlour |
| Rounding | Tax is worked out to the paisa for each rate on the bill. The total is in whole rupees |
| Discounts | Discounts, coupons and loyalty rewards lower the taxable value. They are shared over all lines by amount |
| Invoice number | Such as `INV/26-27/0001`: up to 4 letters the parlour chooses, the financial year, and a number that goes up by one. It starts again each April |
| Cancelled bill | Keeps its number, counts for no tax, and is listed as cancelled in the export |
| Changed bill | Keeps its number and rates. Lines added later get the rates set at that time |
| Older bills | Bills made while GST was off never become invoices |

## What is on the invoice

The words "Tax Invoice"; the parlour's name, address and GSTIN; the invoice number and date; the customer's name and phone; each service or product with its quantity, price and GST rate; the SAC code of the services; taxable value, CGST and SGST for each rate; the total; and a place for a signature.

**Reports → Financial** adds up the taxable value and tax for each rate. Its Excel export has a **GST** sheet and a **GST invoices** sheet with every invoice.

## Please confirm

1. Are 5% on services and 18% on products right for this parlour? Which products have another rate?
2. Is the parlour under the regular scheme? The app must stay off under the composition scheme, which needs a bill of supply instead.
3. Is SAC 9997 enough, or is a longer code needed? Products have no HSN code in the app.
4. Prepaid packages, gift vouchers, advances and credit are taxed in the app when the service is given, not when the money is received. Is that right for each of them?
5. May a cancelled or changed invoice be handled as above, or does it need a credit note?
6. Does any customer need their own GSTIN on the invoice? The app has no place for one.
7. Is the numbering right, including when two phones make bills with different letters?
