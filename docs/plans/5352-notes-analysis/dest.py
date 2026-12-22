DEST={'HOST_ADD':'HOSTS','OBS':'SIGHTINGS','REF':'POINTERS','DESC':'FACTS','INDUCER':'FACTS','BIOLOGY':'FACTS','RANGE':'FACTS','ID':'IDNOTES','TAX':'IDNOTES','LIT':'IDNOTES','CURATION':'CURATION','HEADER':'DROP','OTHER':'DROP'}
def two_stage(k, undescribed):
    if k in ('HOST_ADD','OBS','REF','HEADER'): return DEST[k]
    return 'FACTS' if undescribed else 'IDNOTES'
def full(k, undescribed): return DEST[k]
def hypothesis(k, undescribed): return 'FACTS' if undescribed else 'IDNOTES'
