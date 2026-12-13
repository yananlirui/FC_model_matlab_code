"""Restore approved Excel presentation after MATLAB writes current values.

Formatting only: no simulation, inference, resampling or result-value changes.
The original workbook supplies the already approved Table S5/S6 styles.
"""
from __future__ import annotations
import argparse,copy,hashlib,json,os,pathlib,tempfile,zipfile,posixpath
import xml.etree.ElementTree as ET
from openpyxl import load_workbook
from openpyxl.styles import Font,Alignment,PatternFill,Border,Side
from openpyxl.worksheet.pagebreak import Break,RowBreak
from openpyxl.workbook.properties import CalcProperties
from openpyxl.utils import get_column_letter

def snapshot(book):
    return {(s.title,c.coordinate):(c.data_type,c.value) for s in book
            for row in s for c in row if c.value is not None}

def sheet_parts(archive):
    ns={'s':'http://schemas.openxmlformats.org/spreadsheetml/2006/main'}
    rels=ET.fromstring(archive.read('xl/_rels/workbook.xml.rels'))
    targets={x.get('Id'):x.get('Target') for x in rels}
    wb=ET.fromstring(archive.read('xl/workbook.xml'))
    result={}
    for sheet in wb.find('s:sheets',ns):
        target=targets[sheet.get('{http://schemas.openxmlformats.org/officeDocument/2006/relationships}id')]
        result[sheet.get('name')]=target.lstrip('/') if target.startswith('/') else posixpath.normpath('xl/'+target)
    return result

def preserve_numeric_xml(source,styled):
    """Keep every original numeric XML literal, avoiding writer float rounding."""
    tag='{http://schemas.openxmlformats.org/spreadsheetml/2006/main}'
    with zipfile.ZipFile(source) as src,zipfile.ZipFile(styled) as dst:
        original={};srcparts=sheet_parts(src);dstparts=sheet_parts(dst)
        for name,part in srcparts.items():
            for cell in ET.fromstring(src.read(part)).iter(tag+'c'):
                value=cell.find(tag+'v')
                if cell.get('t','n')=='n' and value is not None and cell.find(tag+'f') is None:
                    original[(name,cell.get('r'))]=value.text
        changed={};restored=set()
        for name,part in dstparts.items():
            tree=ET.fromstring(dst.read(part))
            for cell in tree.iter(tag+'c'):
                key=(name,cell.get('r'))
                if key in original:
                    value=cell.find(tag+'v');assert value is not None
                    value.text=original[key];restored.add(key)
            changed[part]=ET.tostring(tree,encoding='utf-8',xml_declaration=True)
        assert restored==original.keys()
        numeric=str(styled)+'.numeric.xlsx'
        with zipfile.ZipFile(numeric,'w',zipfile.ZIP_DEFLATED) as out:
            for info in dst.infolist():out.writestr(info,changed.get(info.filename,dst.read(info.filename)))
    os.replace(numeric,styled)

def numeric_format(name):
    key=name.lower()
    if key in {'hospital_beds','hospital_beds_per_100k','hospital_beds_per_100000',
               'n','n_simulations','n_paired','population_size','initial_exposed',
               'comparison','step','original_step','matrix_index','from_step','to_step',
               'original_from_step','original_to_step','bootstrap_replicates','bootstrap_seed'}:
        return '#,##0'
    if key in {'acs_ratio','acs_capacity_proportion','overload_probability',
               'overload_mc_ci_lower','overload_mc_ci_upper'}:
        return '0.00##%'
    if 'relative' in key and 'percent' in key:
        return '0.0###"%"'
    return '#,##0.0#####'

def style_data_region(sheet,header_row,max_col,max_row):
    for col in range(1,max_col+1):
        header=sheet.cell(header_row,col);name=str(header.value or '')
        width=25
        if name in {'pathogen','source','target'}:width=18
        if 'condition' in name or name in {'condition_id','baseline_id'}:width=20
        if name in {'direction','pairing','CI_method','baseline_source','paired_source'}:width=45
        sheet.column_dimensions[get_column_letter(col)].width=width
        header.font=Font(name='Arial',size=10,bold=True,color='000000')
        header.fill=PatternFill('solid',fgColor='F2F2F2')
        header.alignment=Alignment(horizontal='center',vertical='center',wrap_text=True)
        header.border=Border(bottom=Side(style='thin',color='B8C4CE'))
        for row in range(header_row+1,max_row+1):
            cell=sheet.cell(row,col)
            cell.font=Font(name='Arial',size=10,color='000000')
            cell.fill=PatternFill(fill_type=None)
            cell.border=Border()
            cell.alignment=Alignment(horizontal='right' if isinstance(cell.value,(int,float)) else 'left',vertical='center')
            cell.number_format=numeric_format(name) if isinstance(cell.value,(int,float)) else 'General'
    sheet.row_dimensions[header_row].height=60
    for row in range(header_row+1,max_row+1):sheet.row_dimensions[row].height=15

def repair_core_namespace(path):
    """Repair MATLAB's blank xsi namespace in core metadata, never cell XML."""
    path=pathlib.Path(path)
    with zipfile.ZipFile(path) as z:
        name='docProps/core.xml'
        if name not in z.namelist():return False
        old=z.read(name)
        new=old.replace(b'xmlns:xsi=" "',b'xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance"')
        if new==old:return False
        handle,temporary=tempfile.mkstemp(suffix='.xlsx',dir=path.parent)
        os.close(handle)
        try:
            with zipfile.ZipFile(temporary,'w') as out:
                for info in z.infolist():out.writestr(info,new if info.filename==name else z.read(info.filename))
        except BaseException:
            pathlib.Path(temporary).unlink(missing_ok=True)
            raise
    os.replace(temporary,path)
    return True

def repair(path,template):
    namespace_repaired=repair_core_namespace(path)
    workbook=load_workbook(path);original=load_workbook(template)
    before=snapshot(workbook)
    for sheet in workbook:
        # The current schema differs from the historical template. Old Excel
        # Table objects retain stale column captions/ref ranges and trigger
        # native Excel recovery. Values remain ordinary, filterable cells.
        for name in list(sheet.tables):del sheet.tables[name]
        sheet.sheet_view.showGridLines=False;sheet.sheet_view.zoomScale=90
        sheet.sheet_view.topLeftCell='A1'
        for selection in sheet.sheet_view.selection:
            selection.activeCell='A1';selection.sqref='A1'
        if sheet.title in {'Table S5','Table S6'}:
            ref=original[sheet.title]
            for merged in list(sheet.merged_cells.ranges):sheet.unmerge_cells(str(merged))
            for row in sheet:
                for cell in row:
                    source=ref.cell(cell.row,cell.column)
                    cell._style=copy.copy(source._style)
                    cell.alignment=copy.copy(source.alignment)
            sheet.column_dimensions.clear()
            for name,dimension in ref.column_dimensions.items():sheet.column_dimensions[name]=copy.copy(dimension)
            for index,dimension in ref.row_dimensions.items():sheet.row_dimensions[index]=copy.copy(dimension)
            for merged in ref.merged_cells.ranges:sheet.merge_cells(str(merged))
            # Use the pre-existing approved presentation width, not MATLAB autofit.
            for col,width in zip('ABCDEF',[18,28,24,24,24,24]):sheet.column_dimensions[col].width=width
            sheet.row_dimensions[36].height=138
            sheet.freeze_panes='B6'
            sheet.print_area='A1:F39';sheet.print_title_rows='1:5'
            sheet.page_setup=copy.copy(ref.page_setup);sheet.page_margins=copy.copy(ref.page_margins)
            sheet.sheet_properties.pageSetUpPr=copy.copy(ref.sheet_properties.pageSetUpPr)
            sheet.row_breaks=RowBreak();sheet.col_breaks=copy.copy(ref.col_breaks)
            # Full-precision source rows remain available below the manuscript table.
            last_col=max(c.column for row in sheet.iter_rows(min_row=44) for c in row if c.value is not None)
            style_data_region(sheet,44,last_col,124)
            # Source-table columns A:F must not resize the manuscript view.
            for col,width in zip('ABCDEF',[18,28,24,24,24,24]):sheet.column_dimensions[col].width=width
            sheet.auto_filter.ref=None
        elif sheet.title=='README':
            sheet.column_dimensions['A'].width=38;sheet.column_dimensions['B'].width=105
            for row in sheet:
                for cell in row:
                    cell.font=Font(name='Arial',size=10,color='000000')
                    cell.alignment=Alignment(vertical='center',wrap_text=True)
            for row in range(1,16):sheet.row_dimensions[row].height=30
            sheet['A1'].font=Font(name='Arial',size=14,bold=True)
            sheet['B1'].font=Font(name='Arial',size=11,bold=True,color='233B50')
            sheet.row_dimensions[1].height=38;sheet.freeze_panes=None;sheet.print_area='A1:B15'
        else:
            last_col=max(c.column for row in sheet for c in row if c.value is not None)
            last_row=max(c.row for row in sheet for c in row if c.value is not None)
            style_data_region(sheet,1,last_col,last_row)
            sheet.freeze_panes='C2';sheet.auto_filter.ref=f'A1:{get_column_letter(last_col)}{last_row}'
            sheet.print_area=f'A1:{get_column_letter(last_col)}{last_row}';sheet.print_title_rows='1:1'
            sheet.page_setup.orientation='landscape';sheet.page_setup.fitToWidth=1;sheet.page_setup.fitToHeight=0
            # Remove stale blank column dimensions from the different historical schema.
            for name in list(sheet.column_dimensions):
                if sheet.column_dimensions[name].min and sheet.column_dimensions[name].min>last_col:
                    del sheet.column_dimensions[name]
    assert snapshot(workbook)==before,'Formatting must not modify any text, point estimate or CI.'
    workbook.calculation=CalcProperties(calcMode='autoNoTable',iterate=True,iterateCount=100,iterateDelta=.001)
    workbook.active=0
    fd,tmp=tempfile.mkstemp(prefix='formatted_',suffix='.xlsx',dir=path.parent);os.close(fd)
    try:
        workbook.save(tmp);workbook.close();original.close()
        preserve_numeric_xml(path,tmp)
        saved=load_workbook(tmp,data_only=False)
        after=snapshot(saved)
        differences=[(key,before.get(key),after.get(key)) for key in before.keys()|after.keys() if before.get(key)!=after.get(key)]
        assert not differences,'Saved workbook values changed: '+ascii(differences[:4])
        for name in ['Table S5','Table S6']:
            s=saved[name];assert s.column_dimensions['A'].width==18
            assert 'A1:F2' in s.merged_cells and 'A36:F39' in s.merged_cells
        for name in ['Fig3A','Fig4_Overload']:
            s=saved[name];headers={s.cell(1,c).value:c for c in range(1,s.max_column+1)}
            assert s.cell(2,headers['hospital_beds']).number_format=='#,##0'
        count=len(before);saved.close();os.replace(tmp,path)
    finally:
        if os.path.exists(tmp):os.unlink(tmp)
    return {'status':'PASS','unchanged_nonempty_cells':count,'values_and_CIs_unchanged':True,
            'MATLAB_core_metadata_namespace_repaired':namespace_repaired,
            'table_style_source':str(template),'encoding':'Unicode strings preserved',
            'fixed':['Merged titles and notes','Template column widths','Header-dependent number formats','Readable data headers','Obsolete structured-table definitions removed']}

if __name__=='__main__':
    ap=argparse.ArgumentParser();ap.add_argument('--workbook',required=True,type=pathlib.Path)
    ap.add_argument('--template',required=True,type=pathlib.Path);ap.add_argument('--report',type=pathlib.Path)
    args=ap.parse_args();result=repair(args.workbook,args.template)
    if args.report:args.report.write_text(json.dumps(result,ensure_ascii=False,indent=2),encoding='utf-8')
    print(json.dumps(result,ensure_ascii=False))
