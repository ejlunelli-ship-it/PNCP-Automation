"""Conferências numéricas de leave-one-UASG-out e B2 versus B5."""
import numpy as np
import pandas as pd

from executar import references


def main():
    prices={0:[1,3],1:[2,4],2:[5,7],3:[11,13]}
    x=pd.DataFrame([(1,0,u,p,np.log(p)) for u,ps in prices.items() for p in ps],
                   columns=["prod","tri","u","p","logp"])
    r=references(x)
    z=r.set_index("u").loc[0]
    external=np.array([2,4,5,7,11,13],float)
    assert z.n_out==6 and z.k_out==3
    assert np.isclose(z.ref_A1,np.log(external).mean())
    assert np.isclose(z.ref_A2,np.log(external.mean()))
    assert np.isclose(z.ref_A3,np.log(np.median(external)))
    assert np.isclose(z.ref_A4,z.ref_A2) and np.isclose(z.ref_A5,z.ref_A1)
    means=np.array([3,6,12],float)
    geoms=np.array([np.sqrt(2*4),np.sqrt(5*7),np.sqrt(11*13)])
    assert np.isclose(z.ref_B2,np.log(means).mean())
    assert np.isclose(z.ref_B5,np.log(geoms).mean())
    assert not np.isclose(z.ref_B2,z.ref_B5)
    # Focal unit 0 has the highest price; it must not affect trimming or the median.
    p={0:[1000,2000,3000],1:[1,2,3],2:[4,5,6],3:[7,8,9],4:[10,11,12]}
    x=pd.DataFrame([(2,0,u,v,np.log(v)) for u,ps in p.items() for v in ps],
                   columns=["prod","tri","u","p","logp"])
    z=references(x).set_index("u").loc[0]
    other=np.arange(1,13,dtype=float)
    assert z.n_out==12
    assert np.isclose(z.ref_A3,np.log(np.median(other)))
    assert np.isclose(z.ref_A4,np.log(other[1:-1].mean()))
    assert np.isclose(z.ref_A5,np.log(other[1:-1]).mean())
    print("fórmulas e exclusão integral da UASG: OK")


if __name__=="__main__":main()
