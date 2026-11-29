package com.base.modules.huolingwms.service;

import com.base.modules.huolingwms.entity.MdGoods;

import java.util.List;

public interface IUserToGoodsService {

    List<MdGoods> query(String userName);
}
