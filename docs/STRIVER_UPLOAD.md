# Upload your Striver sheet

1. Open **Sheets → Striver A2Z → Export Striver CSV template**.
2. Fill the rows with the problems from your own list. Remove empty example rows.
3. Keep `sheet` as `Striver A2Z` to add items to that existing sheet. A different name creates a separate sheet.
4. Import using **Import your Striver list** on that page, or **Sheets → Import CSV or JSON**. You can also use **Paste sheet** for CSV or JSON text.

CSV requires a `title` column. Useful columns are `sheet,section,subsection,order,title,source,source_id,url,pattern_ids`. Problem URLs must use HTTPS. `pattern_ids` is optional; leave it empty until you know the correct stable subpattern ID. Uploaded problems and their memberships are saved to PostgreSQL. Reimporting the same source identity or URL does not create another membership in that sheet.

[One filled example](examples/striver-upload-example.csv) shows the format; it is not the complete Striver catalogue. The importer does not extract lists from a Striver webpage, PDF, or spreadsheet workbook. Export your spreadsheet as CSV first.
