package com.base.modules.huolingwms.controller.dto;

import io.swagger.annotations.ApiModelProperty;
import lombok.Data;

/**
 * @Package com.base.modules.huolingwms.controller.dto
 * @date 2021/5/17 14:28
 * @description
 */
@Data
public class BaComClassfyDTO {
    @ApiModelProperty("id")
    private String id;

    @ApiModelProperty("0启用 1停用")
    private String classflDel;
}
