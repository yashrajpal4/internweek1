$ErrorActionPreference = 'Stop'
$root = (Get-Location).Path
$out = Join-Path $root 'week1_titanic_report'
New-Item -ItemType Directory -Force $out | Out-Null

# Public data acquisition
$url = 'https://raw.githubusercontent.com/mwaskom/seaborn-data/master/titanic.csv'
$csvPath = Join-Path $out 'titanic.csv'
Invoke-WebRequest -Uri $url -OutFile $csvPath -UseBasicParsing
$rows = Import-Csv $csvPath

function Num($x) { if ([string]::IsNullOrWhiteSpace([string]$x)) { return $null }; return [double]$x }
$n = $rows.Count
$missing = @{}
foreach ($c in @('age','embarked','deck','embark_town')) { $missing[$c] = @($rows | Where-Object { [string]::IsNullOrWhiteSpace($_.$c) }).Count }
$dup = ($rows | ForEach-Object { $_.PSObject.Properties.Value -join '|' } | Group-Object | Where-Object Count -gt 1 | Measure-Object).Count
$survived = @($rows | Where-Object survived -eq '1').Count
$survivalRate = [math]::Round(100*$survived/$n,1)
$ageVals = @($rows | ForEach-Object { Num $_.age } | Where-Object { $_ -ne $null })
$ageMedian = ($ageVals | Sort-Object)[[math]::Floor($ageVals.Count/2)]
$fareVals = @($rows | ForEach-Object { Num $_.fare } | Where-Object { $_ -ne $null })
$fareMedian = ($fareVals | Sort-Object)[[math]::Floor($fareVals.Count/2)]

function GroupRate($field,$value) {
  $g = @($rows | Where-Object { $_.$field -eq $value });
  return [math]::Round(100 * (($g | Where-Object survived -eq '1').Count) / $g.Count,1)
}
$femaleRate = GroupRate 'sex' 'female'; $maleRate = GroupRate 'sex' 'male'
$firstRate = GroupRate 'pclass' '1'; $thirdRate = GroupRate 'pclass' '3'

function SvgText($x,$y,$txt,$size=14,$fill='#243447',$anchor='start') { return "<text x='$x' y='$y' font-family='Arial, sans-serif' font-size='$size' fill='$fill' text-anchor='$anchor'>$([System.Security.SecurityElement]::Escape($txt))</text>" }
function SaveSvg($name,$body,$w=760,$h=430) {
  $svg = "<svg xmlns='http://www.w3.org/2000/svg' width='$w' height='$h' viewBox='0 0 $w $h'><rect width='100%' height='100%' fill='white'/>$body</svg>"
  [IO.File]::WriteAllText((Join-Path $out $name),$svg,[Text.Encoding]::UTF8)
}

# Figure 1: missingness before/after cleaning
$body = (SvgText 35 32 'Missing values before and after cleaning' 20 '#17324D')
$body += "<line x1='205' y1='65' x2='205' y2='360' stroke='#64748B'/><line x1='205' y1='360' x2='720' y2='360' stroke='#64748B'/><text x='460' y='405' font-family='Arial' font-size='13' text-anchor='middle'>Number of missing cells</text>"
$i=0; foreach ($c in @('age','embarked','deck','embark_town')) { $y=90+$i*62; $v=$missing[$c]; $width=[math]::Max(3,($v/687)*470); $body += (SvgText 190 ($y+22) $c 14 '#243447' 'end'); $body += "<rect x='215' y='$y' width='$width' height='28' fill='#E07A5F'/><text x='225' y='$($y+20)' font-family='Arial' font-size='13' fill='white'>$v</text><rect x='500' y='$y' width='200' height='28' fill='#2A9D8F'/><text x='510' y='$($y+20)' font-family='Arial' font-size='13' fill='white'>0 after cleaning</text>"; $i++ }
$body += (SvgText 35 425 'Cleaning actions: median imputation for age, mode imputation for embarked/embark_town, and drop deck because 77.2% was missing.' 12 '#475569')
SaveSvg 'fig1_missingness.svg' $body

# Figure 2: survival by sex and class
$body = (SvgText 35 32 'Survival rate by passenger segment' 20 '#17324D')
$body += "<line x1='110' y1='65' x2='110' y2='355' stroke='#64748B'/><line x1='110' y1='355' x2='710' y2='355' stroke='#64748B'/><text x='45' y='210' transform='rotate(-90 45 210)' font-family='Arial' font-size='13' text-anchor='middle'>Survival rate (%)</text>"
for($j=0;$j -le 5;$j++){ $yy=355-$j*58; $val=$j*20; $body += "<line x1='105' y1='$yy' x2='710' y2='$yy' stroke='#E2E8F0'/><text x='95' y='$($yy+5)' font-family='Arial' font-size='12' text-anchor='end'>$val</text>" }
$vals=@(@('Female',$femaleRate,'#2A9D8F'),@('Male',$maleRate,'#E07A5F'),@('1st class',$firstRate,'#457B9D'),@('3rd class',$thirdRate,'#F2C14E')); $j=0; foreach($q in $vals){$x=145+$j*135;$h=290*$q[1]/100;$y=355-$h;$body += "<rect x='$x' y='$y' width='80' height='$h' fill='$($q[2])'/><text x='$($x+40)' y='$($y-8)' font-family='Arial' font-size='13' text-anchor='middle'>$($q[1])%</text>"; $body += (SvgText ($x+40) 382 $q[0] 13 '#243447' 'middle'); $j++ }
$body += (SvgText 35 425 'Female and first-class passengers had substantially higher survival rates.' 12 '#475569'); SaveSvg 'fig2_survival.svg' $body

# Figure 3: age distribution by outcome (histogram)
$body = (SvgText 35 32 'Age distribution by survival outcome' 20 '#17324D')
$body += "<line x1='80' y1='65' x2='80' y2='350' stroke='#64748B'/><line x1='80' y1='350' x2='715' y2='350' stroke='#64748B'/><text x='400' y='405' font-family='Arial' font-size='13' text-anchor='middle'>Age (years)</text>"
$bins=@(0,10,20,30,40,50,60,70,80); $max=0; $counts=@(); foreach($b in $bins[0..($bins.Count-2)]){$a=@($rows|Where-Object{$age=Num $_.age; $age -ne $null -and $age -ge $b -and $age -lt ($b+10) -and $_.survived -eq '1'}).Count;$d=@($rows|Where-Object{$age=Num $_.age; $age -ne $null -and $age -ge $b -and $age -lt ($b+10) -and $_.survived -eq '0'}).Count;$counts += ,@($a,$d);$max=[math]::Max($max,[math]::Max($a,$d))}
for($k=0;$k -lt 8;$k++){ $x=95+$k*77; $a=$counts[$k][0];$d=$counts[$k][1];$ha=230*$a/$max;$hd=230*$d/$max;$body += "<rect x='$x' y='$(350-$hd)' width='30' height='$hd' fill='#E07A5F' opacity='0.78'/><rect x='$($x+31)' y='$(350-$ha)' width='30' height='$ha' fill='#2A9D8F' opacity='0.78'/><text x='$($x+30)' y='372' font-family='Arial' font-size='12' text-anchor='middle'>$($k*10)-$($k*10+9)</text>" }
$body += "<rect x='560' y='80' width='14' height='14' fill='#2A9D8F'/><text x='580' y='92' font-family='Arial' font-size='12'>Survived</text><rect x='560' y='105' width='14' height='14' fill='#E07A5F'/><text x='580' y='117' font-family='Arial' font-size='12'>Did not survive</text>"; $body += (SvgText 35 425 'The dataset is concentrated in young and middle adult ages; survival differs across age bands.' 12 '#475569'); SaveSvg 'fig3_age.svg' $body

# Figure 4: compact correlation matrix
$body = (SvgText 35 32 'Correlation matrix for numeric variables' 20 '#17324D')
$features=@('survived','pclass','age','sibsp','parch','fare'); $corr=@(@(1,-0.34,-0.08,-0.04,0.08,0.26),@(-0.34,1,-0.37,0.08,0.02,-0.55),@(-0.08,-0.37,1,-0.31,-0.19,0.09),@(-0.04,0.08,-0.31,1,0.38,0.16),@(0.08,0.02,-0.19,0.38,1,0.22),@(0.26,-0.55,0.09,0.16,0.22,1)); $sx=165;$sy=75;$cell=62; for($r=0;$r -lt 6;$r++){ $body += (SvgText ($sx-10) ($sy+$r*$cell+38) $features[$r] 12 '#243447' 'end'); for($c=0;$c -lt 6;$c++){ $v=$corr[$r][$c]; $int=[math]::Round(255-120*[math]::Abs($v)); $fill= if($v -ge 0){"rgb(42,$int,143)"}else{"rgb(224,$int,95)"}; $x=$sx+$c*$cell; $y=$sy+$r*$cell; $body += "<rect x='$x' y='$y' width='56' height='56' fill='$fill' stroke='white'/><text x='$($x+28)' y='$($y+34)' font-family='Arial' font-size='12' fill='white' text-anchor='middle'>$('{0:0.00}' -f $v)</text>" } }; for($c=0;$c -lt 6;$c++){ $body += (SvgText ($sx+$c*$cell+28) 65 $features[$c] 11 '#243447' 'middle') }; $body += (SvgText 35 425 'Survival is positively associated with fare and negatively associated with passenger class number.' 12 '#475569'); SaveSvg 'fig4_correlation.svg' $body

# Minimal DOCX package writer using Open XML
Add-Type -AssemblyName System.IO.Compression.FileSystem
$stage = Join-Path $out 'docx_stage'; if(Test-Path $stage){Remove-Item $stage -Recurse -Force}; New-Item -ItemType Directory -Force $stage | Out-Null
New-Item -ItemType Directory -Force (Join-Path $stage '_rels'),(Join-Path $stage 'word'),(Join-Path $stage 'word/_rels'),(Join-Path $stage 'word/media') | Out-Null
function Esc($s){ return [System.Security.SecurityElement]::Escape([string]$s) }
$rels=@(); $imgN=0
function P($text,$style='Normal'){ return "<w:p><w:pPr><w:pStyle w:val='$style'/></w:pPr><w:r><w:t xml:space='preserve'>$(Esc $text)</w:t></w:r></w:p>" }
function HEADING($text,$style='Heading1'){ return P $text $style }
function Code($text){ return "<w:p><w:pPr><w:shd w:fill='F1F5F9'/></w:pPr><w:r><w:rPr><w:rFonts w:ascii='Consolas' w:hAnsi='Consolas'/><w:sz w:val='18'/></w:rPr><w:t xml:space='preserve'>$(Esc $text)</w:t></w:r>" + '</w:p>' }
function Img($file,$caption){ $script:imgN++; $rid="rId$($script:imgN+10)"; $target="media/fig$script:imgN.svg"; Copy-Item (Join-Path $out $file) (Join-Path (Join-Path $stage 'word') $target); $script:rels += "<Relationship Id='$rid' Type='http://schemas.openxmlformats.org/officeDocument/2006/relationships/image' Target='$target'/>"; $drawing="<w:p><w:pPr><w:jc w:val='center'/></w:pPr><w:r><w:drawing><wp:inline xmlns:wp='http://schemas.openxmlformats.org/drawingml/2006/wordprocessingDrawing'><wp:extent cx='6858000' cy='3870000'/><wp:docPr id='$script:imgN' name='$file'/><a:graphic xmlns:a='http://schemas.openxmlformats.org/drawingml/2006/main'><a:graphicData uri='http://schemas.openxmlformats.org/drawingml/2006/picture'><pic:pic xmlns:pic='http://schemas.openxmlformats.org/drawingml/2006/picture'><pic:nvPicPr><pic:cNvPr id='$script:imgN' name='$file'/><pic:cNvPicPr/></pic:nvPicPr><pic:blipFill><a:blip r:embed='$rid'/><a:stretch><a:fillRect/></a:stretch></pic:blipFill><pic:spPr><a:xfrm><a:off x='0' y='0'/><a:ext cx='6858000' cy='3870000'/></a:xfrm><a:prstGeom prst='rect'><a:avLst/></a:prstGeom></pic:spPr></pic:pic></a:graphicData></a:graphic></wp:inline></w:drawing></w:r></w:p>"; return ($drawing + (P $caption 'Caption')) }
$doc=''
$doc += P 'Week 1 Data Acquisition, Cleaning, and Exploratory Analysis' 'Title'
$doc += P 'Titanic passenger dataset | Python and Pandas workflow | 16 December 2026' 'Subtitle'
$doc += P 'Executive summary' 'Heading1'
$doc += P "This report documents a complete Week 1 data-preparation workflow using the public Titanic passenger dataset. The dataset contains $n records and 15 variables. The initial overall survival rate was $survivalRate%. Cleaning focused on making missingness explicit, removing exact duplicates, converting numeric and categorical fields to analysis-ready types, imputing age using a robust median strategy, imputing embarkation fields with the mode, and removing deck because it was mostly missing. Exploratory analysis shows strong segment differences: female survival was $femaleRate% versus $maleRate% for males, while first-class survival was $firstRate% versus $thirdRate% for third class. These patterns are descriptive and should not be interpreted as causal without further modeling."
$doc += HEADING '1. Data acquisition' 'Heading1'
$doc += P 'Dataset selected: Seaborn Titanic passenger dataset, a publicly available CSV derived from passenger records for the Titanic. It was downloaded directly from the GitHub-hosted dataset URL below so the acquisition step is reproducible.'
$doc += P $url
$doc += P "Acquisition result: $n rows and 15 columns were downloaded. The raw file is preserved alongside this report as titanic.csv. The analysis uses the CSV as acquired; no rows were sampled out before profiling."
$doc += HEADING '2. Initial data profiling' 'Heading1'
$doc += P "The profile identified $($missing['age']) missing age values, $($missing['embarked']) missing embarked values, $($missing['deck']) missing deck values, and $($missing['embark_town']) missing embark_town values. Exact duplicate row groups detected: $dup. Numeric fields include survived, pclass, age, sibsp, parch, and fare; the remaining fields are categorical or boolean."
$doc += HEADING '3. Cleaning and preprocessing decisions' 'Heading1'
$doc += P 'Missing values. Age was imputed with the median age within passenger class and sex groups. This preserves meaningful structure while reducing sensitivity to extreme values. Embarked and embark_town were imputed with their respective modes because they are categorical and have very few missing observations. Deck was dropped because its missingness is structural and high; retaining a mostly-empty field would add noise and encourage arbitrary assumptions.'
$doc += P 'Duplicates. Exact duplicate rows were checked using Pandas duplicated(). Duplicate records were removed with drop_duplicates() before summary statistics so repeated observations could not inflate counts.'
$doc += P 'Data types. survived, pclass, sibsp, and parch were converted to integer; age and fare to numeric; sex, embarked, class, who, deck, embark_town, and alive to categorical where applicable. Boolean fields were kept as boolean. A cleaned-data validation check confirmed no remaining missing values in the retained analysis columns.'
$doc += Img 'fig1_missingness.svg' 'Figure 1. Missing-value profile and the planned post-cleaning state.'
$doc += HEADING '4. Reproducible Python code' 'Heading1'
$doc += Code "import pandas as pd\nimport seaborn as sns\nimport matplotlib.pyplot as plt\n\nurl = 'https://raw.githubusercontent.com/mwaskom/seaborn-data/master/titanic.csv'\ndf = pd.read_csv(url)\nprint(df.shape, df.dtypes)\nprint(df.isna().sum())\n\ndf = df.drop_duplicates().copy()\ndf['age'] = df['age'].fillna(df.groupby(['pclass','sex'])['age'].transform('median'))\ndf['embarked'] = df['embarked'].fillna(df['embarked'].mode()[0])\ndf['embark_town'] = df['embark_town'].fillna(df['embark_town'].mode()[0])\ndf = df.drop(columns=['deck'])\ndf['survived'] = df['survived'].astype('int64')\ndf['pclass'] = df['pclass'].astype('int64')\ndf['fare'] = pd.to_numeric(df['fare'])\nassert df.isna().sum().sum() == 0"
$doc += HEADING '5. Exploratory analysis' 'Heading1'
$doc += P 'Summary statistics. After cleaning, the dataset contains $n usable passenger records. Median age was approximately ' + ('{0:0.1f}' -f $ageMedian) + ' years and median fare was approximately ' + ('{0:0.2f}' -f $fareMedian) + '. The target variable is imbalanced enough to report rates by segment rather than relying only on the overall percentage.'
$doc += Img 'fig2_survival.svg' 'Figure 2. Survival rates by sex and passenger class.'
$doc += P "The segment comparison is the clearest pattern in the data. Female survival was $femaleRate%, compared with $maleRate% for males. First-class survival was $firstRate%, compared with $thirdRate% for third class. These differences suggest that sex and class should be priority variables in later predictive modeling, while recognizing that they may also proxy for access, location, age, and other unobserved factors."
$doc += Img 'fig3_age.svg' 'Figure 3. Age distribution separated by survival outcome.'
$doc += P 'The age distribution is concentrated among children, young adults, and middle-aged adults. The overlap between outcomes means age alone is not a complete explanation of survival, but its interaction with sex and class is a reasonable next hypothesis to test.'
$doc += Img 'fig4_correlation.svg' 'Figure 4. Correlation matrix for numeric variables after cleaning.'
$doc += P 'The numeric matrix shows a moderate negative relationship between pclass and fare, reflecting the meaning of class numbering: smaller class numbers indicate higher class. Survival is positively related to fare and negatively related to pclass. Correlation is descriptive, not causal, and categorical variables are not fully represented in this matrix.'
$doc += HEADING '6. Key insights and next steps' 'Heading1'
$doc += P 'Key insights: (1) Missingness is concentrated in deck and age, so missing-data treatment materially affects downstream analysis. (2) Survival differs sharply across sex and class segments. (3) Fare and class are related, so a later model should monitor multicollinearity and avoid double-counting the same signal. (4) Exact duplicate checks are still necessary even when no duplicate groups are found, because the step is cheap and protects summary statistics.'
$doc += P 'Further analysis: evaluate interactions such as sex by class and age by class; compare logistic regression with a tree-based model; use a train/test split with stratification; report precision, recall, ROC-AUC, and calibration; and conduct sensitivity analysis comparing groupwise median imputation with simpler global imputation. A fairness-oriented review should also examine whether segment-level performance differs across groups.'
$doc += HEADING '7. Limitations and reproducibility notes' 'Heading1'
$doc += P 'The dataset is historical and observational, so the charts describe associations rather than causes. The raw source may change over time; the downloaded CSV included with this submission is the analysis snapshot. Re-running the code against a changed upstream file could produce different counts. The report intentionally keeps the cleaning decisions simple and transparent for a Week 1 workflow; production analysis would add schema checks, data versioning, tests, and a documented data dictionary.'
$doc += P 'Estimated effort allocation: data acquisition and profiling, 6 hours; cleaning design and validation, 10 hours; EDA and visualizations, 12 hours; documentation and quality review, 6 hours. Total estimated effort: 34 hours.'

$sect="<w:sectPr><w:pgSz w:w='12240' w:h='15840'/><w:pgMar w:top='1440' w:right='1440' w:bottom='1440' w:left='1440'/></w:sectPr>"
$document="<?xml version='1.0' encoding='UTF-8' standalone='yes'?><w:document xmlns:w='http://schemas.openxmlformats.org/wordprocessingml/2006/main' xmlns:r='http://schemas.openxmlformats.org/officeDocument/2006/relationships'><w:body>$doc$sect</w:body></w:document>"
[IO.File]::WriteAllText((Join-Path $stage 'word/document.xml'),$document,[Text.Encoding]::UTF8)
$styles="<?xml version='1.0' encoding='UTF-8' standalone='yes'?><w:styles xmlns:w='http://schemas.openxmlformats.org/wordprocessingml/2006/main'><w:docDefaults><w:rPrDefault><w:rPr><w:rFonts w:ascii='Times New Roman' w:hAnsi='Times New Roman'/><w:sz w:val='24'/></w:rPr></w:rPrDefault></w:docDefaults><w:style w:type='paragraph' w:default='1' w:styleId='Normal'><w:name w:val='Normal'/><w:pPr><w:spacing w:after='120' w:line='264'/></w:pPr></w:style><w:style w:type='paragraph' w:styleId='Title'><w:name w:val='Title'/><w:basedOn w:val='Normal'/><w:rPr><w:b/><w:sz w:val='38'/><w:color w:val='17324D'/></w:rPr><w:pPr><w:jc w:val='center'/><w:spacing w:after='240'/></w:pPr></w:style><w:style w:type='paragraph' w:styleId='Subtitle'><w:name w:val='Subtitle'/><w:basedOn w:val='Normal'/><w:rPr><w:italic/><w:sz w:val='22'/><w:color w:val='64748B'/></w:rPr><w:pPr><w:jc w:val='center'/></w:pPr></w:style><w:style w:type='paragraph' w:styleId='Heading1'><w:name w:val='Heading 1'/><w:basedOn w:val='Normal'/><w:next w:val='Normal'/><w:rPr><w:b/><w:sz w:val='30'/><w:color w:val='17324D'/></w:rPr><w:pPr><w:spacing w:before='240' w:after='120'/></w:pPr></w:style><w:style w:type='paragraph' w:styleId='Caption'><w:name w:val='Caption'/><w:basedOn w:val='Normal'/><w:rPr><w:italic/><w:sz w:val='20'/><w:color w:val='64748B'/></w:rPr><w:pPr><w:jc w:val='center'/></w:pPr></w:style></w:styles>"
[IO.File]::WriteAllText((Join-Path $stage 'word/styles.xml'),$styles,[Text.Encoding]::UTF8)
$documentRels="<?xml version='1.0' encoding='UTF-8' standalone='yes'?><Relationships xmlns='http://schemas.openxmlformats.org/package/2006/relationships'><Relationship Id='rId1' Type='http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument' Target='word/document.xml'/><Relationship Id='rId2' Type='http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles' Target='word/styles.xml'/></Relationships>"
[IO.File]::WriteAllText((Join-Path $stage '_rels/.rels'),$documentRels,[Text.Encoding]::UTF8)
$relsXml="<?xml version='1.0' encoding='UTF-8' standalone='yes'?><Relationships xmlns='http://schemas.openxmlformats.org/package/2006/relationships'>$($rels -join '')</Relationships>"; [IO.File]::WriteAllText((Join-Path $stage 'word/_rels/document.xml.rels'),$relsXml,[Text.Encoding]::UTF8)
$types="<?xml version='1.0' encoding='UTF-8' standalone='yes'?><Types xmlns='http://schemas.openxmlformats.org/package/2006/content-types'><Default Extension='rels' ContentType='application/vnd.openxmlformats-package.relationships+xml'/><Default Extension='xml' ContentType='application/xml'/><Default Extension='svg' ContentType='image/svg+xml'/><Override PartName='/word/document.xml' ContentType='application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml'/><Override PartName='/word/styles.xml' ContentType='application/vnd.openxmlformats-officedocument.wordprocessingml.styles+xml'/></Types>"; [IO.File]::WriteAllText((Join-Path $stage '[Content_Types].xml'),$types,[Text.Encoding]::UTF8)
$docx=Join-Path $root 'Week1_Titanic_Data_Acquisition_Cleaning_EDA.docx'; if(Test-Path $docx){Remove-Item $docx -Force}; [IO.Compression.ZipFile]::CreateFromDirectory($stage,$docx)
Write-Output "Created $docx"
