import collections
FACT={'DESC','OBS','INDUCER','BIOLOGY','RANGE'}; ED={'ID','TAX','LIT'}
def route(kinds, undescribed):
    ks=[k for k in kinds if k not in ('HEADER','OTHER')]
    if not ks: return 'EDITORIAL'
    s=set(ks)
    if s<= {'HOST_ADD','REF','OBS'} and 'HOST_ADD' in s: return 'HOST_ADDITIONS'
    if s<= {'OBS','REF'} and 'OBS' in s: return 'SIGHTINGS'
    if s<= {'REF'}: return 'POINTERS'
    if s<= {'CURATION','REF'}: return 'CURATION'
    n=len(ks); fact=sum(k in FACT for k in ks); ed=sum(k in ED or k in ('CURATION','REF') for k in ks)
    if undescribed and fact/n>=0.6: return 'DESCRIPTION'
    if ed/n>=0.6 and 'HOST_ADD' not in s: return 'EDITORIAL'
    if not undescribed and fact/n>=0.6: return 'DESCRIPTION'
    return 'MIXED'
